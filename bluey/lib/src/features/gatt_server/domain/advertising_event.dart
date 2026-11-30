import 'package:meta/meta.dart';

import 'advertised_content.dart';
import 'advertising_phase.dart';

/// What a step of advertising raises for others to hear of.
///
/// Sealed so that whoever publishes these switches over every kind with no
/// default, and a new kind does not compile until it is published.
@immutable
sealed class AdvertisingEvent {
  const AdvertisingEvent();

  /// When the input that raised it came.
  DateTime get at;
}

/// The radio has been asked to advertise.
final class AdvertisingBeganStarting extends AdvertisingEvent {
  const AdvertisingBeganStarting(this.at);

  @override
  final DateTime at;

  @override
  bool operator ==(Object other) =>
      other is AdvertisingBeganStarting && other.at == at;

  @override
  int get hashCode => Object.hash(AdvertisingBeganStarting, at);
}

/// The radio now advertises [content].
final class AdvertisingStarted extends AdvertisingEvent {
  const AdvertisingStarted(this.content, this.at);

  final AdvertisedContent content;

  @override
  final DateTime at;

  @override
  bool operator ==(Object other) =>
      other is AdvertisingStarted && other.content == content && other.at == at;

  @override
  int get hashCode => Object.hash(AdvertisingStarted, content, at);
}

/// The radio has been asked to stop advertising.
final class AdvertisingBeganStopping extends AdvertisingEvent {
  const AdvertisingBeganStopping(this.at);

  @override
  final DateTime at;

  @override
  bool operator ==(Object other) =>
      other is AdvertisingBeganStopping && other.at == at;

  @override
  int get hashCode => Object.hash(AdvertisingBeganStopping, at);
}

/// Advertising stopped, for [end].
final class AdvertisingStopped extends AdvertisingEvent {
  const AdvertisingStopped(this.end, this.at);

  final AdvertisingEnd end;

  @override
  final DateTime at;

  @override
  bool operator ==(Object other) =>
      other is AdvertisingStopped && other.end == end && other.at == at;

  @override
  int get hashCode => Object.hash(AdvertisingStopped, end, at);
}
