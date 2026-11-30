import 'package:meta/meta.dart';

import '../../../shared/domain/radio_outage.dart';
import 'advertising_ask.dart';
import 'advertising_failure.dart';

/// Who asked advertising to stop, which decides how it ends.
enum StopCause { request, timeLimit }

/// Why advertising stopped, so an app can tell a stop it asked for, or a
/// time limit that ran out, from a failure or a lost radio.
@immutable
sealed class AdvertisingEnd {
  const AdvertisingEnd();
}

/// The app asked for advertising to stop.
final class EndedOnRequest extends AdvertisingEnd {
  const EndedOnRequest();

  @override
  bool operator ==(Object other) => other is EndedOnRequest;

  @override
  int get hashCode => (EndedOnRequest).hashCode;
}

/// The ask's time limit ran out.
final class EndedByTimeout extends AdvertisingEnd {
  const EndedByTimeout();

  @override
  bool operator ==(Object other) => other is EndedByTimeout;

  @override
  int get hashCode => (EndedByTimeout).hashCode;
}

/// The platform refused to start what was asked.
final class EndedByFailure extends AdvertisingEnd {
  const EndedByFailure(this.failure);

  final AdvertisingFailure failure;

  @override
  bool operator ==(Object other) =>
      other is EndedByFailure && other.failure == failure;

  @override
  int get hashCode => Object.hash(EndedByFailure, failure);
}

/// The radio became unusable, which ends advertising whatever it was doing.
final class EndedByRadioOutage extends AdvertisingEnd {
  const EndedByRadioOutage(this.outage);

  final RadioOutage outage;

  @override
  bool operator ==(Object other) =>
      other is EndedByRadioOutage && other.outage == outage;

  @override
  int get hashCode => Object.hash(EndedByRadioOutage, outage);
}

/// Where advertising stands, in GATT Server's own words; the edge
/// translates it for apps. No phase is final: after any end a later ask can
/// advertise again.
@immutable
sealed class AdvertisingPhase {
  const AdvertisingPhase();
}

/// Nothing is advertised.
final class AdvertisingIdle extends AdvertisingPhase {
  const AdvertisingIdle();

  @override
  bool operator ==(Object other) => other is AdvertisingIdle;

  @override
  int get hashCode => (AdvertisingIdle).hashCode;
}

/// The radio has been asked to advertise [ask] and has not yet confirmed.
final class AdvertisingStarting extends AdvertisingPhase {
  const AdvertisingStarting(this.ask);

  final AdvertisingAsk ask;

  @override
  bool operator ==(Object other) =>
      other is AdvertisingStarting && other.ask == ask;

  @override
  int get hashCode => Object.hash(AdvertisingStarting, ask);
}

/// The radio advertises [ask].
final class AdvertisingOn extends AdvertisingPhase {
  const AdvertisingOn(this.ask);

  final AdvertisingAsk ask;

  @override
  bool operator ==(Object other) => other is AdvertisingOn && other.ask == ask;

  @override
  int get hashCode => Object.hash(AdvertisingOn, ask);
}

/// The radio has been asked to stop advertising [ask]; [by] says whether a
/// request or the time limit asked, so the end it reaches is the right one.
final class AdvertisingStopping extends AdvertisingPhase {
  const AdvertisingStopping(this.ask, this.by);

  final AdvertisingAsk ask;
  final StopCause by;

  @override
  bool operator ==(Object other) =>
      other is AdvertisingStopping && other.ask == ask && other.by == by;

  @override
  int get hashCode => Object.hash(AdvertisingStopping, ask, by);
}

/// The radio is stopping [old] so that it can then start [next]: a start
/// alone would not replace what Android already advertises.
final class AdvertisingReplacing extends AdvertisingPhase {
  const AdvertisingReplacing(this.old, this.next);

  final AdvertisingAsk old;
  final AdvertisingAsk next;

  @override
  bool operator ==(Object other) =>
      other is AdvertisingReplacing && other.old == old && other.next == next;

  @override
  int get hashCode => Object.hash(AdvertisingReplacing, old, next);
}
