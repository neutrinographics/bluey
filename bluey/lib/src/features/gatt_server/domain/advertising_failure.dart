import 'package:meta/meta.dart';

import '../../../shared/domain/failure.dart';

/// Why the platform refused to advertise, in GATT Server's words.
enum AdvertisingRefusalReason { dataTooLarge, notSupported, unknown }

/// Everything a start or stop of advertising can answer instead of success.
///
/// Sealed so the edge's translator switches over it with no default: a new
/// kind does not compile until the edge says what an app is told. Each
/// failure is equal by value.
@immutable
sealed class AdvertisingFailure implements Failure {
  const AdvertisingFailure();
}

/// The platform refused to advertise what was asked.
final class AdvertisingRefused extends AdvertisingFailure {
  const AdvertisingRefused(this.reason);

  final AdvertisingRefusalReason reason;

  @override
  String get message => switch (reason) {
    AdvertisingRefusalReason.dataTooLarge =>
      'Advertising was refused: what was asked does not fit in a packet.',
    AdvertisingRefusalReason.notSupported =>
      'Advertising was refused: this device does not support it.',
    AdvertisingRefusalReason.unknown =>
      'Advertising was refused for a reason the platform did not give.',
  };

  @override
  bool operator ==(Object other) =>
      other is AdvertisingRefused && other.reason == reason;

  @override
  int get hashCode => Object.hash(AdvertisingRefused, reason);
}

/// The app has not been granted what advertising needs.
final class AdvertisingPermissionMissing extends AdvertisingFailure {
  const AdvertisingPermissionMissing(this.permission);

  /// The platform's name for what was not granted.
  final String permission;

  @override
  String get message => 'Advertising needs the $permission permission.';

  @override
  bool operator ==(Object other) =>
      other is AdvertisingPermissionMissing && other.permission == permission;

  @override
  int get hashCode => Object.hash(AdvertisingPermissionMissing, permission);
}

/// The radio is off or cannot advertise.
final class AdvertisingRadioUnavailable extends AdvertisingFailure {
  const AdvertisingRadioUnavailable();

  @override
  String get message => 'Advertising cannot run: the radio is not available.';

  @override
  bool operator ==(Object other) => other is AdvertisingRadioUnavailable;

  @override
  int get hashCode => (AdvertisingRadioUnavailable).hashCode;
}

/// A failure GATT Server has no word for; keeps the platform's detail and
/// cause so nothing is lost on the way to the app.
final class UnexpectedAdvertisingFailure extends AdvertisingFailure {
  const UnexpectedAdvertisingFailure(
    this.detail, {
    this.code,
    required this.cause,
  });

  final String detail;

  /// The platform's own code, when it gave one.
  final String? code;

  final Object cause;

  @override
  String get message => 'Advertising failed unexpectedly: $detail.';

  @override
  bool operator ==(Object other) =>
      other is UnexpectedAdvertisingFailure &&
      other.detail == detail &&
      other.code == code &&
      other.cause == cause;

  @override
  int get hashCode =>
      Object.hash(UnexpectedAdvertisingFailure, detail, code, cause);
}
