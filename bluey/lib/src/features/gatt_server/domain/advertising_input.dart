import '../../../shared/domain/radio_outage.dart';
import 'advertising_ask.dart';
import 'advertising_failure.dart';

/// Everything that can happen to advertising. The set is closed, so an
/// `Advertising` that answers each of them answers everything it can meet.
sealed class AdvertisingInput {
  const AdvertisingInput();
}

/// A server asked to advertise [ask].
final class StartAsked extends AdvertisingInput {
  const StartAsked(this.ask);

  final AdvertisingAsk ask;
}

/// A server asked for advertising to stop.
final class StopAsked extends AdvertisingInput {
  const StopAsked();
}

/// The time limit the last step kept ran out.
final class TimeLimitReached extends AdvertisingInput {
  const TimeLimitReached();
}

/// The start in flight settled: the radio advertises.
final class RadioStarted extends AdvertisingInput {
  const RadioStarted();
}

/// The platform refused the start in flight.
final class RadioStartFailed extends AdvertisingInput {
  const RadioStartFailed(this.failure);

  final AdvertisingFailure failure;
}

/// The stop in flight settled: the radio advertises nothing.
final class RadioStopped extends AdvertisingInput {
  const RadioStopped();
}

/// The stop in flight failed, so the radio still advertises.
final class RadioStopFailed extends AdvertisingInput {
  const RadioStopFailed(this.failure);

  final AdvertisingFailure failure;
}

/// The radio became unusable.
final class RadioWentAway extends AdvertisingInput {
  const RadioWentAway(this.outage);

  final RadioOutage outage;
}
