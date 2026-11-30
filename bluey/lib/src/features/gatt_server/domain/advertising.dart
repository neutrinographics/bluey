import 'package:meta/meta.dart';

import 'advertising_ask.dart';
import 'advertising_duty.dart';
import 'advertising_event.dart';
import 'advertising_failure.dart';
import 'advertising_input.dart';
import 'advertising_phase.dart';

/// The answer to one input: advertising as it now stands, what it raised,
/// and what its owner must now do.
final class AdvertisingStep {
  AdvertisingStep(
    this.advertising, {
    List<AdvertisingEvent> events = const [],
    this.duty,
    this.timeLimit,
    this.outcome,
  }) : events = List.unmodifiable(events);

  /// Advertising after the input.
  final Advertising advertising;

  /// What the step raised, in order.
  final List<AdvertisingEvent> events;

  /// What the owner must now do to the radio, or null when nothing is due.
  final AdvertisingDuty? duty;

  /// Null leaves the timer as it is.
  final TimeLimit? timeLimit;

  /// Null while an ask is still in flight, or when none is.
  final AskOutcome? outcome;
}

/// The one thing the radio advertises for every server of a `Bluey`, which
/// decides what each input does to it, so the state follows the radio.
///
/// It is a value: [on] answers the next advertising and leaves this one as
/// it was. Asks never overlap, since its owner serves one at a time: an ask
/// while a start or stop is in flight, and a radio answer nobody asked for,
/// are programming errors.
@immutable
final class Advertising {
  /// Nothing advertised.
  const Advertising.idle() : phase = const AdvertisingIdle();

  const Advertising._(this.phase);

  /// Where advertising stands.
  final AdvertisingPhase phase;

  /// Answers what [input], which came at [at], does to advertising.
  AdvertisingStep on(
    AdvertisingInput input, {
    required DateTime at,
  }) => switch ((phase, input)) {
    (AdvertisingIdle(), StartAsked(:final ask)) => AdvertisingStep(
      Advertising._(AdvertisingStarting(ask)),
      events: [AdvertisingBeganStarting(at)],
      duty: StartAdvertising(ask),
    ),
    (AdvertisingOn(ask: final old), StartAsked(:final ask))
        when ask.advertisesTheSameAs(old) =>
      AdvertisingStep(
        Advertising._(AdvertisingOn(ask)),
        timeLimit: _limitOf(ask),
        outcome: const AskMet(),
      ),
    (AdvertisingOn(ask: final old), StartAsked(:final ask)) => AdvertisingStep(
      Advertising._(AdvertisingReplacing(old, ask)),
      events: [AdvertisingBeganStopping(at)],
      duty: const StopAdvertising(),
    ),
    (AdvertisingIdle(), StopAsked()) => AdvertisingStep(
      this,
      outcome: const AskMet(),
    ),
    (AdvertisingOn(:final ask), StopAsked()) => _stopping(
      ask,
      StopCause.request,
      at,
    ),
    (AdvertisingOn(:final ask), TimeLimitReached()) => _stopping(
      ask,
      StopCause.timeLimit,
      at,
    ),
    (
      AdvertisingIdle() ||
          AdvertisingStarting() ||
          AdvertisingStopping() ||
          AdvertisingReplacing(),
      TimeLimitReached(),
    ) =>
      AdvertisingStep(this),
    (
      AdvertisingStarting() || AdvertisingStopping() || AdvertisingReplacing(),
      StartAsked() || StopAsked(),
    ) =>
      throw StateError('An ask came while another was in flight.'),
    (AdvertisingStarting(:final ask), RadioStarted()) => AdvertisingStep(
      Advertising._(AdvertisingOn(ask)),
      events: [AdvertisingStarted(ask.content, at)],
      timeLimit: _limitOf(ask),
      outcome: const AskMet(),
    ),
    (AdvertisingStarting(), RadioStartFailed(:final failure)) =>
      AdvertisingStep(
        const Advertising.idle(),
        events: [AdvertisingStopped(EndedByFailure(failure), at)],
        timeLimit: const KeepUnlimited(),
        outcome: AskFailed(failure),
      ),
    (
      AdvertisingIdle() ||
          AdvertisingOn() ||
          AdvertisingStopping() ||
          AdvertisingReplacing(),
      RadioStarted() || RadioStartFailed(),
    ) =>
      throw StateError('A start settled while no start was in flight.'),
    (AdvertisingStopping(:final by), RadioStopped()) => AdvertisingStep(
      const Advertising.idle(),
      events: [AdvertisingStopped(_endOf(by), at)],
      timeLimit: const KeepUnlimited(),
      outcome: by == StopCause.request ? const AskMet() : null,
    ),
    (AdvertisingReplacing(:final next), RadioStopped()) => AdvertisingStep(
      Advertising._(AdvertisingStarting(next)),
      events: [
        AdvertisingStopped(const EndedOnRequest(), at),
        AdvertisingBeganStarting(at),
      ],
      duty: StartAdvertising(next),
      timeLimit: const KeepUnlimited(),
    ),
    (
      AdvertisingStopping(:final ask, :final by),
      RadioStopFailed(:final failure),
    ) =>
      AdvertisingStep(
        Advertising._(AdvertisingOn(ask)),
        events: [AdvertisingStarted(ask.content, at)],
        timeLimit: by == StopCause.timeLimit ? const KeepUnlimited() : null,
        outcome: by == StopCause.request ? AskFailed(failure) : null,
      ),
    (AdvertisingReplacing(:final old), RadioStopFailed(:final failure)) =>
      AdvertisingStep(
        Advertising._(AdvertisingOn(old)),
        events: [AdvertisingStarted(old.content, at)],
        outcome: AskFailed(failure),
      ),
    (
      AdvertisingIdle() || AdvertisingStarting() || AdvertisingOn(),
      RadioStopped() || RadioStopFailed(),
    ) =>
      throw StateError('A stop settled while no stop was in flight.'),
    (AdvertisingIdle(), RadioWentAway()) => AdvertisingStep(this),
    (
      AdvertisingStarting() ||
          AdvertisingOn() ||
          AdvertisingStopping() ||
          AdvertisingReplacing(),
      RadioWentAway(:final outage),
    ) =>
      AdvertisingStep(
        const Advertising.idle(),
        events: [AdvertisingStopped(EndedByRadioOutage(outage), at)],
        timeLimit: const KeepUnlimited(),
        outcome:
            _askInFlight
                ? const AskFailed(AdvertisingRadioUnavailable())
                : null,
      ),
  };

  /// Whether a server is waiting on the radio's answer; a stop the time
  /// limit asked for has nobody waiting.
  bool get _askInFlight => switch (phase) {
    AdvertisingStarting() || AdvertisingReplacing() => true,
    AdvertisingStopping(:final by) => by == StopCause.request,
    AdvertisingIdle() || AdvertisingOn() => false,
  };

  AdvertisingStep _stopping(AdvertisingAsk ask, StopCause by, DateTime at) =>
      AdvertisingStep(
        Advertising._(AdvertisingStopping(ask, by)),
        events: [AdvertisingBeganStopping(at)],
        duty: const StopAdvertising(),
      );
}

TimeLimit _limitOf(AdvertisingAsk ask) => switch (ask.timeLimit) {
  final Duration duration => KeepFor(duration),
  null => const KeepUnlimited(),
};

AdvertisingEnd _endOf(StopCause by) => switch (by) {
  StopCause.request => const EndedOnRequest(),
  StopCause.timeLimit => const EndedByTimeout(),
};
