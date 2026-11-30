import 'package:meta/meta.dart';

import 'advertising_ask.dart';
import 'advertising_failure.dart';

/// What the owner of advertising must now do to the radio because of a
/// step, which the aggregate cannot do itself: it touches no radio.
@immutable
sealed class AdvertisingDuty {
  const AdvertisingDuty();
}

/// Ask the radio to advertise [ask], and feed back how the start settled.
final class StartAdvertising extends AdvertisingDuty {
  const StartAdvertising(this.ask);

  final AdvertisingAsk ask;

  @override
  bool operator ==(Object other) =>
      other is StartAdvertising && other.ask == ask;

  @override
  int get hashCode => Object.hash(StartAdvertising, ask);
}

/// Ask the radio to stop advertising, and feed back how the stop settled.
final class StopAdvertising extends AdvertisingDuty {
  const StopAdvertising();

  @override
  bool operator ==(Object other) => other is StopAdvertising;

  @override
  int get hashCode => (StopAdvertising).hashCode;
}

/// What the owner's one timer must now do, so when a time limit starts,
/// restarts and ends is decided here and nowhere else.
@immutable
sealed class TimeLimit {
  const TimeLimit();
}

/// Start the limit, or start it again, to run out after [duration].
final class KeepFor extends TimeLimit {
  const KeepFor(this.duration);

  final Duration duration;

  @override
  bool operator ==(Object other) =>
      other is KeepFor && other.duration == duration;

  @override
  int get hashCode => Object.hash(KeepFor, duration);
}

/// End any limit that runs.
final class KeepUnlimited extends TimeLimit {
  const KeepUnlimited();

  @override
  bool operator ==(Object other) => other is KeepUnlimited;

  @override
  int get hashCode => (KeepUnlimited).hashCode;
}

/// How the ask in flight ended, when a step ends one.
@immutable
sealed class AskOutcome {
  const AskOutcome();
}

/// The radio now does what was asked.
final class AskMet extends AskOutcome {
  const AskMet();

  @override
  bool operator ==(Object other) => other is AskMet;

  @override
  int get hashCode => (AskMet).hashCode;
}

/// What was asked could not be done, for [failure].
final class AskFailed extends AskOutcome {
  const AskFailed(this.failure);

  final AdvertisingFailure failure;

  @override
  bool operator ==(Object other) =>
      other is AskFailed && other.failure == failure;

  @override
  int get hashCode => Object.hash(AskFailed, failure);
}
