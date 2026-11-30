import 'package:bluey/src/features/gatt_server/application/advertising_session.dart';
import 'package:bluey/src/features/gatt_server/domain/advertised_content.dart';
import 'package:bluey/src/features/gatt_server/domain/advertising_ask.dart';
import 'package:bluey/src/features/gatt_server/domain/advertising_event.dart';
import 'package:bluey/src/features/gatt_server/domain/advertising_failure.dart';
import 'package:bluey/src/features/gatt_server/domain/advertising_phase.dart';
import 'package:bluey/src/shared/application/log_level.dart';
import 'package:bluey/src/shared/domain/either.dart';
import 'package:bluey/src/shared/domain/radio_outage.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../fixtures/either_results.dart';
import '../../../fixtures/features/gatt_server/application/ports/in_memory_advertiser.dart';
import '../../../fixtures/features/gatt_server/application/ports/recording_advertising_events.dart';
import '../../../fixtures/shared/application/recording_log.dart';

final _instant = DateTime.utc(2026, 11, 30, 9);

AdvertisingAsk _ask(String name, {Duration? timeLimit}) => AdvertisingAsk(
  content: AdvertisedContent(name: name),
  timeLimit: timeLimit,
);

final class _Rig {
  _Rig({InMemoryAdvertiser? advertiser})
    : advertiser = advertiser ?? InMemoryAdvertiser() {
    session = AdvertisingSession(
      advertiser: this.advertiser,
      events: events,
      log: log,
      now: () => _instant,
    );
    phases.add(session.phase);
    session.phases.listen(phases.add);
  }

  final InMemoryAdvertiser advertiser;
  final RecordingAdvertisingEvents events = RecordingAdvertisingEvents();
  final RecordingLog log = RecordingLog();
  final List<AdvertisingPhase> phases = [];
  late final AdvertisingSession session;
}

void main() {
  group('start then stop', () {
    test('asks the radio once each, passes every phase and raises the four '
        'events at the injected instant', () {
      fakeAsync((async) {
        // arrange
        final rig = _Rig();
        final a = _ask('a');

        // act
        final started = rig.session.start(a);
        async.flushMicrotasks();
        final stopped = rig.session.stop();
        async.flushMicrotasks();

        // assert
        expect(resultOf(started), const Right<AdvertisingFailure, void>(null));
        expect(resultOf(stopped), const Right<AdvertisingFailure, void>(null));
        expect(rig.advertiser.startsAsked, 1);
        expect(rig.advertiser.stopsAsked, 1);
        expect(rig.phases, [
          const AdvertisingIdle(),
          AdvertisingStarting(a),
          AdvertisingOn(a),
          AdvertisingStopping(a, StopCause.request),
          const AdvertisingIdle(),
        ]);
        expect(rig.events.raised, [
          AdvertisingBeganStarting(_instant),
          AdvertisingStarted(a.content, _instant),
          AdvertisingBeganStopping(_instant),
          AdvertisingStopped(const EndedOnRequest(), _instant),
        ]);
      });
    });
  });

  group('replacing', () {
    test('a refused restart leaves the radio quiet and the state idle', () {
      fakeAsync((async) {
        // arrange
        final rig = _Rig();
        rig.session.start(_ask('a'));
        async.flushMicrotasks();
        rig.advertiser.failNextStart(AdvertisingRefusalReason.dataTooLarge);

        // act
        final second = rig.session.start(_ask('b'));
        async.flushMicrotasks();
        final stopped = rig.session.stop();
        async.flushMicrotasks();

        // assert
        expect(
          resultOf(second),
          const Left<AdvertisingFailure, void>(
            AdvertisingRefused(AdvertisingRefusalReason.dataTooLarge),
          ),
        );
        expect(resultOf(stopped), const Right<AdvertisingFailure, void>(null));
        expect(rig.advertiser.stopsAsked, 1);
        expect(rig.session.phase, const AdvertisingIdle());
        expect(rig.advertiser.advertising, isNull);
      });
    });

    test('a new ask stops the radio, then starts it with the new ask', () {
      fakeAsync((async) {
        // arrange
        final rig = _Rig();
        final a = _ask('a');
        final b = _ask('b');
        rig.session.start(a);
        async.flushMicrotasks();

        // act
        final second = rig.session.start(b);
        async.flushMicrotasks();

        // assert
        expect(resultOf(second), const Right<AdvertisingFailure, void>(null));
        expect(rig.advertiser.asks, [a, b]);
        expect(rig.advertiser.stopsAsked, 1);
        expect(rig.advertiser.advertising, b.content);
        expect(rig.phases.skip(3), [
          AdvertisingReplacing(a, b),
          AdvertisingStarting(b),
          AdvertisingOn(b),
        ]);
      });
    });

    test('the same ask again calls the radio for nothing and restarts its '
        'time limit', () {
      fakeAsync((async) {
        // arrange
        final rig = _Rig();
        rig.session.start(_ask('a', timeLimit: const Duration(seconds: 10)));
        async.elapse(const Duration(seconds: 6));

        // act
        final again = rig.session.start(
          _ask('a', timeLimit: const Duration(seconds: 10)),
        );
        async.flushMicrotasks();
        async.elapse(const Duration(seconds: 9, milliseconds: 999));
        final stopsBeforeTheLimit = rig.advertiser.stopsAsked;
        async.elapse(const Duration(milliseconds: 1));

        // assert
        expect(resultOf(again), const Right<AdvertisingFailure, void>(null));
        expect(rig.advertiser.startsAsked, 1);
        expect(stopsBeforeTheLimit, 0);
        expect(rig.advertiser.stopsAsked, 1);
        expect(rig.session.phase, const AdvertisingIdle());
      });
    });
  });

  group('time limit', () {
    test('stops the radio at exactly the limit and ends by timeout', () {
      fakeAsync((async) {
        // arrange
        final rig = _Rig();
        final a = _ask('a', timeLimit: const Duration(seconds: 5));

        // act
        rig.session.start(a);
        async.elapse(const Duration(seconds: 4, milliseconds: 999));
        final stopsBefore = rig.advertiser.stopsAsked;
        async.elapse(const Duration(milliseconds: 1));

        // assert
        expect(stopsBefore, 0);
        expect(rig.advertiser.stopsAsked, 1);
        expect(
          rig.events.raised.last,
          AdvertisingStopped(const EndedByTimeout(), _instant),
        );
        expect(rig.session.phase, const AdvertisingIdle());
        expect(async.pendingTimers, isEmpty);
      });
    });
  });

  group('a failed stop', () {
    test('answers why and leaves the radio advertising', () {
      fakeAsync((async) {
        // arrange
        final rig = _Rig();
        final a = _ask('a');
        rig.session.start(a);
        async.flushMicrotasks();
        rig.advertiser.failNextStop();

        // act
        final stopped = rig.session.stop();
        async.flushMicrotasks();

        // assert
        expect(resultOf(stopped), isA<Left<AdvertisingFailure, void>>());
        expect(rig.session.phase, AdvertisingOn(a));
      });
    });

    test("a time limit's failed stop logs one error and a later stop still "
        'works', () {
      fakeAsync((async) {
        // arrange
        final rig = _Rig();
        rig.session.start(_ask('a', timeLimit: const Duration(seconds: 5)));
        async.flushMicrotasks();
        rig.advertiser.failNextStop();

        // act
        async.elapse(const Duration(seconds: 5));
        final stopped = rig.session.stop();
        async.flushMicrotasks();

        // assert
        final errors = rig.log.records.where(
          (line) => line.level == BlueyLogLevel.error,
        );
        expect(errors, hasLength(1));
        expect(errors.single.context, 'bluey.server');
        expect(errors.single.message, 'advertising time limit stop failed');
        expect(errors.single.errorCode, 'UnexpectedAdvertisingFailure');
        expect(resultOf(stopped), const Right<AdvertisingFailure, void>(null));
        expect(rig.advertiser.stopsAsked, 2);
        expect(rig.session.phase, const AdvertisingIdle());
      });
    });
  });

  group('an outage', () {
    test('while on leaves idle with no timer pending', () {
      fakeAsync((async) {
        // arrange
        final rig = _Rig();
        rig.session.start(_ask('a', timeLimit: const Duration(seconds: 5)));
        async.flushMicrotasks();

        // act
        rig.advertiser.outage(RadioOutage.off);
        async.flushMicrotasks();

        // assert
        expect(rig.session.phase, const AdvertisingIdle());
        expect(
          rig.events.raised.last,
          AdvertisingStopped(
            const EndedByRadioOutage(RadioOutage.off),
            _instant,
          ),
        );
        expect(async.pendingTimers, isEmpty);
      });
    });

    test('while a start is held fails that start, and the late platform '
        'answer is dropped', () {
      fakeAsync((async) {
        // arrange
        final rig = _Rig();
        rig.advertiser.holdNextStart();
        final started = rig.session.start(_ask('a'));
        async.flushMicrotasks();

        // act
        rig.advertiser.outage(RadioOutage.off);
        async.flushMicrotasks();
        rig.advertiser.releaseStart();
        async.flushMicrotasks();

        // assert
        expect(
          resultOf(started),
          const Left<AdvertisingFailure, void>(AdvertisingRadioUnavailable()),
        );
        expect(rig.session.phase, const AdvertisingIdle());
        expect(rig.advertiser.advertising, isNull);
      });
    });
  });

  group('an outage while a requested stop is in flight', () {
    test('fails the stop and the next ask is still served', () {
      fakeAsync((async) {
        // arrange
        final rig = _Rig();
        rig.session.start(_ask('a'));
        async.flushMicrotasks();
        rig.advertiser.holdNextStop();
        final stopped = rig.session.stop();
        final b = _ask('b');
        final next = rig.session.start(b);
        async.flushMicrotasks();

        // act
        rig.advertiser.outage(RadioOutage.off);
        async.flushMicrotasks();
        rig.advertiser.releaseStop();
        async.flushMicrotasks();

        // assert
        expect(
          resultOf(stopped),
          const Left<AdvertisingFailure, void>(AdvertisingRadioUnavailable()),
        );
        expect(resultOf(next), const Right<AdvertisingFailure, void>(null));
        expect(rig.session.phase, AdvertisingOn(b));
      });
    });
  });

  group('an outage reported from inside a step', () {
    test('waits for the step, and the start that step asked for is dropped '
        'when it settles', () {
      fakeAsync((async) {
        // arrange
        final rig = _Rig(advertiser: InMemoryAdvertiser(outagesAtOnce: true));
        rig.events.whenRaised = (event) {
          if (event is AdvertisingBeganStarting) {
            rig.advertiser.outage(RadioOutage.off);
          }
        };

        // act
        final started = rig.session.start(_ask('a'));
        async.flushMicrotasks();

        // assert
        expect(
          resultOf(started),
          const Left<AdvertisingFailure, void>(AdvertisingRadioUnavailable()),
        );
        expect(rig.session.phase, const AdvertisingIdle());
        expect(rig.events.raised, [
          AdvertisingBeganStarting(_instant),
          AdvertisingStopped(
            const EndedByRadioOutage(RadioOutage.off),
            _instant,
          ),
        ]);
      });
    });
  });

  group('asks made without waiting', () {
    test('two starts in one turn are served in order and the radio ends '
        'advertising the second', () {
      fakeAsync((async) {
        // arrange
        final rig = _Rig();
        final a = _ask('a');
        final b = _ask('b');

        // act
        final first = rig.session.start(a);
        final second = rig.session.start(b);
        async.flushMicrotasks();

        // assert
        expect(resultOf(first), const Right<AdvertisingFailure, void>(null));
        expect(resultOf(second), const Right<AdvertisingFailure, void>(null));
        expect(rig.advertiser.asks, [a, b]);
        expect(rig.advertiser.stopsAsked, 1);
        expect(rig.advertiser.advertising, b.content);
        expect(rig.session.phase, AdvertisingOn(b));
      });
    });

    test('a stop made while a replace is in flight is served after it', () {
      fakeAsync((async) {
        // arrange
        final rig = _Rig();
        rig.session.start(_ask('a'));
        async.flushMicrotasks();
        final replaced = rig.session.start(_ask('b'));

        // act
        final stopped = rig.session.stop();
        async.flushMicrotasks();

        // assert
        expect(resultOf(replaced), const Right<AdvertisingFailure, void>(null));
        expect(resultOf(stopped), const Right<AdvertisingFailure, void>(null));
        expect(rig.advertiser.stopsAsked, 2);
        expect(rig.advertiser.advertising, isNull);
        expect(rig.session.phase, const AdvertisingIdle());
      });
    });

    test('dispose while a start is held stops the radio once it settles and '
        'leaves no timer', () {
      fakeAsync((async) {
        // arrange
        final rig = _Rig();
        rig.advertiser.holdNextStart();
        final started = rig.session.start(
          _ask('a', timeLimit: const Duration(seconds: 30)),
        );
        async.flushMicrotasks();

        // act
        final disposed = rig.session.dispose();
        async.flushMicrotasks();
        rig.advertiser.releaseStart();
        async.flushMicrotasks();

        // assert
        resultOf(disposed);
        expect(resultOf(started), const Right<AdvertisingFailure, void>(null));
        expect(rig.advertiser.stopsAsked, 1);
        expect(rig.advertiser.advertising, isNull);
        expect(async.pendingTimers, isEmpty);
      });
    });

    test('after dispose a start is a programming error and a stop asks the '
        'radio nothing', () {
      fakeAsync((async) {
        // arrange
        final rig = _Rig();
        rig.session.start(_ask('a'));
        async.flushMicrotasks();
        resultOf(rig.session.dispose());

        // act
        final stopped = rig.session.stop();
        async.flushMicrotasks();

        // assert
        expect(() => rig.session.start(_ask('b')), throwsStateError);
        expect(resultOf(stopped), const Right<AdvertisingFailure, void>(null));
        expect(rig.advertiser.stopsAsked, 1);
      });
    });

    test("a disposal's failed stop logs one error, and a stop after it asks "
        'the radio again', () {
      fakeAsync((async) {
        // arrange
        final rig = _Rig();
        rig.session.start(_ask('a'));
        async.flushMicrotasks();
        rig.advertiser.failNextStop();

        // act
        resultOf(rig.session.dispose());
        final stopped = rig.session.stop();
        async.flushMicrotasks();

        // assert
        final errors = rig.log.records.where(
          (line) => line.level == BlueyLogLevel.error,
        );
        expect(errors, hasLength(1));
        expect(errors.single.context, 'bluey.server');
        expect(errors.single.message, 'advertising stop on dispose failed');
        expect(errors.single.errorCode, 'UnexpectedAdvertisingFailure');
        expect(resultOf(stopped), const Right<AdvertisingFailure, void>(null));
        expect(rig.advertiser.stopsAsked, 2);
        expect(rig.advertiser.advertising, isNull);
        expect(rig.session.phase, const AdvertisingIdle());
      });
    });
  });
}
