import '../../features/gatt_server/domain/advertising_failure.dart';
import '../../shared/exceptions.dart';

/// The exception an app gets for [failure], so a failure below the edge
/// reaches an app as the exception it already catches for the same cause.
BlueyException advertisingFailureAsException(
  AdvertisingFailure failure,
) => switch (failure) {
  AdvertisingRefused(:final reason) => AdvertisingException(_reasonOf(reason)),
  AdvertisingPermissionMissing(:final permission) => PermissionDeniedException([
    permission,
  ]),
  AdvertisingRadioUnavailable() => const BluetoothUnavailableException(),
  UnexpectedAdvertisingFailure(:final detail, :final code, :final cause) =>
    BlueyPlatformException(detail, code: code, cause: cause),
};

AdvertisingFailureReason _reasonOf(
  AdvertisingRefusalReason reason,
) => switch (reason) {
  AdvertisingRefusalReason.dataTooLarge => AdvertisingFailureReason.dataTooBig,
  AdvertisingRefusalReason.notSupported =>
    AdvertisingFailureReason.notSupported,
  AdvertisingRefusalReason.unknown => AdvertisingFailureReason.unknown,
};
