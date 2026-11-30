import 'package:bluey_platform_interface/bluey_platform_interface.dart'
    as platform;

import '../../../../shared/domain/either.dart';
import '../../../../shared/domain/radio_outage.dart';
import '../../../../shared/infrastructure/radio_outages.dart';
import '../../application/ports/advertiser.dart';
import '../../domain/advertise_mode.dart';
import '../../domain/advertising_ask.dart';
import '../../domain/advertising_failure.dart';
import 'platform_advertising_failures.dart';

/// GATT Server's [Advertiser] over [platform.BlueyPlatform], so the
/// advertising session runs on a phone exactly as it runs over the in-memory
/// double.
///
/// Supplementary services go to the scan response, which keeps them out of
/// the primary packet's budget. The platform's own time limit is never used:
/// the session ends advertising on its own clock, the same on both platforms.
final class PlatformAdvertiser implements Advertiser {
  PlatformAdvertiser(platform.BlueyPlatform platform) : _platform = platform;

  final platform.BlueyPlatform _platform;

  @override
  Future<Either<AdvertisingFailure, void>> start(AdvertisingAsk ask) =>
      _answer(() => _platform.startAdvertising(_configOf(ask)));

  @override
  Future<Either<AdvertisingFailure, void>> stop() =>
      _answer(_platform.stopAdvertising);

  @override
  Stream<RadioOutage> get outages => radioOutagesOf(_platform);
}

Future<Either<AdvertisingFailure, void>> _answer(
  Future<void> Function() call,
) async {
  try {
    await call();
  } on Object catch (error) {
    return Left(advertisingFailureFrom(error));
  }
  return const Right(null);
}

platform.PlatformAdvertiseConfig _configOf(AdvertisingAsk ask) {
  final content = ask.content;
  return platform.PlatformAdvertiseConfig(
    name: content.name,
    serviceUuids: [
      for (final service in content.services) service.toString().toLowerCase(),
    ],
    scanResponseServiceUuids: [
      for (final service in content.supplementaryServices)
        service.toString().toLowerCase(),
    ],
    manufacturerDataCompanyId: content.manufacturerData?.companyId,
    manufacturerData: content.manufacturerData?.data,
    timeoutMs: null,
    mode: _platformModeOf(ask.mode),
  );
}

platform.PlatformAdvertiseMode? _platformModeOf(AdvertiseMode? mode) =>
    switch (mode) {
      AdvertiseMode.lowPower => platform.PlatformAdvertiseMode.lowPower,
      AdvertiseMode.balanced => platform.PlatformAdvertiseMode.balanced,
      AdvertiseMode.lowLatency => platform.PlatformAdvertiseMode.lowLatency,
      null => null,
    };
