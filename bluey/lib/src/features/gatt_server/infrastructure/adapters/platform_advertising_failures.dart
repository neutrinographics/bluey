import 'package:bluey_platform_interface/bluey_platform_interface.dart';

import '../../../../shared/infrastructure/platform_errors.dart' as platform;
import '../../domain/advertising_failure.dart';

/// Everything BlueyPlatform can throw at a start or stop of advertising, in
/// GATT Server's words, so no platform exception climbs above the adapter.
///
/// Anything the platform should not throw is still answered, as an
/// [UnexpectedAdvertisingFailure] that keeps what was thrown.
AdvertisingFailure advertisingFailureFrom(Object error) => switch (error) {
  PlatformAdvertiseDataTooLargeException() => const AdvertisingRefused(
    AdvertisingRefusalReason.dataTooLarge,
  ),
  _ => switch (platform.platformErrorOf(error)) {
    platform.PermissionDenied(:final permission) =>
      AdvertisingPermissionMissing(permission),
    platform.RadioUnavailable() => const AdvertisingRadioUnavailable(),
    platform.Unexpected(:final detail, :final code, :final cause) =>
      UnexpectedAdvertisingFailure(detail, code: code, cause: cause),
  },
};
