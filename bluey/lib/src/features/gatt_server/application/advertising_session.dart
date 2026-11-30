import 'dart:async';
import 'dart:collection';

import '../../../shared/application/log.dart';
import '../../../shared/application/log_level.dart';
import '../../../shared/application/now.dart';
import '../../../shared/domain/either.dart';
import '../../../shared/domain/radio_outage.dart';
import '../domain/advertising.dart';
import '../domain/advertising_ask.dart';
import '../domain/advertising_duty.dart';
import '../domain/advertising_failure.dart';
import '../domain/advertising_input.dart';
import '../domain/advertising_phase.dart';
import 'ports/advertiser.dart';
import 'ports/advertising_events.dart';

/// Runs the one [Advertising] every server of a `Bluey` shares: it serves
/// their asks one at a time in the order made, does what each step answers
/// over the [Advertiser], and keeps the one timer the steps tell it to keep,
/// so what is advertised, and when it ends, is decided by the aggregate alone.
final class AdvertisingSession {
  AdvertisingSession({
    required Advertiser advertiser,
    required AdvertisingEvents events,
    required Log log,
    required Now now,
  }) : _advertiser = advertiser,
       _events = events,
       _log = log,
       _now = now {
    _outages = advertiser.outages.listen(_outage);
  }

  final Advertiser _advertiser;
  final AdvertisingEvents _events;
  final Log _log;
  final Now _now;
  final StreamController<AdvertisingPhase> _phases =
      StreamController<AdvertisingPhase>.broadcast();
  final Queue<_Ask> _waiting = Queue();
  final Queue<AdvertisingInput> _inputs = Queue();
  late final StreamSubscription<RadioOutage> _outages;
  Advertising _advertising = const Advertising.idle();
  _Ask? _serving;
  bool _radioBusy = false;
  bool _stepping = false;
  int _generation = 0;
  Timer? _timer;
  Future<void>? _disposal;

  /// Where advertising stands now.
  AdvertisingPhase get phase => _advertising.phase;

  /// Each phase advertising moves to, once each.
  Stream<AdvertisingPhase> get phases => _phases.stream;

  /// Answers once the radio advertises [ask], or why it does not. A
  /// [StateError] once the session is disposed.
  Future<Either<AdvertisingFailure, void>> start(AdvertisingAsk ask) {
    if (_disposal != null) {
      throw StateError('The advertising session is disposed.');
    }
    return _enqueue(StartAsked(ask));
  }

  /// Answers once the radio advertises nothing, or why it still does. It
  /// still serves after [dispose]: when the disposal's stop failed the radio
  /// is asked again, and otherwise nothing is advertised and nothing is asked.
  Future<Either<AdvertisingFailure, void>> stop() =>
      _enqueue(const StopAsked());

  /// Serves the asks already made, stops the radio if it still advertises,
  /// and lets go of the timer and the radio's outages.
  Future<void> dispose() => _disposal ??= _shutDown();

  Future<void> _shutDown() async {
    final stopped = await _enqueue(const StopAsked());
    if (stopped case Left(:final value)) {
      _logUnansweredStopFailure('advertising stop on dispose failed', value);
    }
    _timer?.cancel();
    _timer = null;
    unawaited(_outages.cancel());
    unawaited(_phases.close());
  }

  Future<Either<AdvertisingFailure, void>> _enqueue(AdvertisingInput input) {
    final ask = _Ask(input);
    _waiting.add(ask);
    _serveNext();
    return ask.answer.future;
  }

  /// Hands the aggregate the next ask only while nothing is in flight, so it
  /// never meets an ask during a start, stop or replace.
  void _serveNext() {
    while (!_stepping &&
        !_radioBusy &&
        _serving == null &&
        _waiting.isNotEmpty) {
      final ask = _serving = _waiting.removeFirst();
      _feed(ask.input);
    }
  }

  /// Steps inputs one at a time, so one that arrives while a step is being
  /// carried out, from a listener or the radio, waits for it to finish.
  void _feed(AdvertisingInput input) {
    _inputs.add(input);
    if (_stepping) return;
    _stepping = true;
    try {
      while (_inputs.isNotEmpty) {
        final next = _inputs.removeFirst();
        if (next is RadioWentAway) _forgetRadioCallInFlight();
        _carryOut(_advertising.on(next, at: _now()));
      }
    } finally {
      _stepping = false;
    }
    _serveNext();
  }

  void _carryOut(AdvertisingStep step) {
    final before = _advertising.phase;
    _advertising = step.advertising;
    if (_advertising.phase != before && !_phases.isClosed) {
      _phases.add(_advertising.phase);
    }
    for (final event in step.events) {
      _events.raise(event);
    }
    _keep(step.timeLimit);
    _settle(step.outcome);
    switch (step.duty) {
      case StartAdvertising(:final ask):
        _run(
          () => _advertiser.start(ask),
          settled: const RadioStarted(),
          failed: RadioStartFailed.new,
        );
      case StopAdvertising():
        _run(
          _advertiser.stop,
          settled: const RadioStopped(),
          failed: RadioStopFailed.new,
        );
      case null:
        break;
    }
  }

  void _keep(TimeLimit? limit) {
    switch (limit) {
      case KeepFor(:final duration):
        _timer?.cancel();
        _timer = Timer(duration, _timeLimitReached);
      case KeepUnlimited():
        _timer?.cancel();
        _timer = null;
      case null:
        break;
    }
  }

  void _timeLimitReached() {
    _timer = null;
    _feed(const TimeLimitReached());
  }

  void _settle(AskOutcome? outcome) {
    final ask = _serving;
    if (outcome == null || ask == null) return;
    _serving = null;
    ask.answer.complete(switch (outcome) {
      AskMet() => const Right(null),
      AskFailed(:final failure) => Left(failure),
    });
  }

  /// Feeds back how [call] settled, unless an outage reset advertising
  /// meanwhile, even one reported from inside the call: the aggregate then
  /// no longer waits on it.
  void _run(
    Future<Either<AdvertisingFailure, void>> Function() call, {
    required AdvertisingInput settled,
    required AdvertisingInput Function(AdvertisingFailure) failed,
  }) {
    final generation = _generation;
    _radioBusy = true;
    unawaited(
      call().then((answer) {
        if (generation != _generation) return;
        _radioBusy = false;
        switch (answer) {
          case Left(:final value):
            _logIfTimeLimitStopFailed(value);
            _feed(failed(value));
          case Right():
            _feed(settled);
        }
      }),
    );
  }

  /// Every failed radio call passes here, but only a stop the time limit
  /// asked for has nobody to answer, so its failure would otherwise go unseen.
  void _logIfTimeLimitStopFailed(AdvertisingFailure failure) {
    if (_advertising.phase case AdvertisingStopping(by: StopCause.timeLimit)) {
      _logUnansweredStopFailure('advertising time limit stop failed', failure);
    }
  }

  /// The radio still advertises and no caller will hear why.
  void _logUnansweredStopFailure(String message, AdvertisingFailure failure) {
    _log.log(
      BlueyLogLevel.error,
      'bluey.server',
      message,
      data: {'error': failure.message},
      errorCode: failure.runtimeType.toString(),
    );
  }

  void _outage(RadioOutage outage) => _feed(RadioWentAway(outage));

  /// Done as the outage is stepped, not as it arrives, so a call a step
  /// before it made is forgotten too.
  void _forgetRadioCallInFlight() {
    _generation++;
    _radioBusy = false;
  }
}

/// One ask waiting its turn, and the answer its caller holds.
final class _Ask {
  _Ask(this.input);

  final AdvertisingInput input;
  final Completer<Either<AdvertisingFailure, void>> answer = Completer();
}
