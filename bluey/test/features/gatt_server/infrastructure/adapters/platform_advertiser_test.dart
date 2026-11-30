import 'dart:typed_data';

import 'package:bluey/bluey.dart' show Bluey, ManufacturerData, UUID;
import 'package:bluey/src/features/gatt_server/domain/advertise_mode.dart';
import 'package:bluey/src/features/gatt_server/domain/advertised_content.dart';
import 'package:bluey/src/features/gatt_server/domain/advertising_ask.dart';
import 'package:bluey/src/features/gatt_server/domain/advertising_failure.dart';
import 'package:bluey/src/features/gatt_server/infrastructure/adapters/platform_advertiser.dart';
import 'package:bluey/src/lifecycle.dart' as lifecycle;
import 'package:bluey/src/shared/domain/either.dart';
import 'package:bluey/src/shared/domain/radio_outage.dart';
import 'package:bluey_platform_interface/bluey_platform_interface.dart'
    as platform;
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_test/flutter_test.dart';

import '../../../../fakes/fake_platform.dart';
import '../../../../fixtures/features/gatt_server/application/ports/advertiser_contract.dart';

final _heartRate = UUID('0000180D-0000-1000-8000-00805F9B34FB');
final _battery = UUID.short(0x180F);
final _control = UUID(lifecycle.controlServiceUuid);
final _apple = ManufacturerData(0x004C, Uint8List.fromList([1, 2, 3]));

void main() {
  advertiserContract(
    'PlatformAdvertiser over FakeBlueyPlatform',
    () => _FakePlatformHarness(),
  );

  late FakeBlueyPlatform fake;
  late PlatformAdvertiser advertiser;

  setUp(() {
    fake = FakeBlueyPlatform();
    advertiser = PlatformAdvertiser(fake);
  });

  group('what the platform is asked', () {
    test(
      'services are asked for as lower-case text in the order given',
      () async {
        // arrange
        final ask = AdvertisingAsk(
          content: AdvertisedContent(services: [_heartRate, _battery]),
        );

        // act
        await advertiser.start(ask);

        // assert
        expect(fake.advertiseConfig?.serviceUuids, [
          '0000180d-0000-1000-8000-00805f9b34fb',
          '0000180f-0000-1000-8000-00805f9b34fb',
        ]);
      },
    );

    test('supplementary services go to the scan response', () async {
      // arrange
      final ask = AdvertisingAsk(
        content: AdvertisedContent(
          services: [_heartRate],
          supplementaryServices: [_control],
        ),
      );

      // act
      await advertiser.start(ask);

      // assert
      expect(fake.advertiseConfig?.serviceUuids, [_heartRate.toString()]);
      expect(fake.advertiseConfig?.scanResponseServiceUuids, [
        lifecycle.controlServiceUuid,
      ]);
    });

    test('a time limit is never handed to the platform', () async {
      // arrange
      final ask = AdvertisingAsk(
        content: AdvertisedContent(name: 'Bluey'),
        timeLimit: const Duration(seconds: 30),
      );

      // act
      await advertiser.start(ask);

      // assert
      expect(fake.advertiseConfig?.timeoutMs, isNull);
    });

    for (final (mode, expected) in [
      (AdvertiseMode.lowPower, platform.PlatformAdvertiseMode.lowPower),
      (AdvertiseMode.balanced, platform.PlatformAdvertiseMode.balanced),
      (AdvertiseMode.lowLatency, platform.PlatformAdvertiseMode.lowLatency),
      (null, null),
    ]) {
      test('mode $mode asks for $expected', () async {
        // arrange
        final ask = AdvertisingAsk(content: AdvertisedContent(), mode: mode);

        // act
        await advertiser.start(ask);

        // assert
        expect(fake.advertiseConfig?.mode, expected);
      });
    }
  });

  group('the same config BlueyServer.startAdvertising asks for', () {
    final cases = <String, _Arguments>{
      'a name alone': const _Arguments(name: 'Bluey'),
      'nothing at all': const _Arguments(),
      'services, manufacturer data and a mode': _Arguments(
        name: 'Thermometer',
        services: [_heartRate, _battery],
        manufacturerData: _apple,
        mode: AdvertiseMode.lowPower,
      ),
      'a timeout': const _Arguments(
        name: 'Bluey',
        timeout: Duration(seconds: 30),
      ),
      'a peer-discoverable server': _Arguments(
        services: [_heartRate],
        peerDiscoverable: true,
      ),
      'a peer-discoverable server that lists the control service': _Arguments(
        services: [_heartRate, _control],
        peerDiscoverable: true,
      ),
    };

    for (final MapEntry(key: name, value: arguments) in cases.entries) {
      test('for $name, but with no time limit', () async {
        // arrange
        final server = await _whatTheServerAsks(arguments);

        // act
        await advertiser.start(arguments.ask);

        // assert
        expect(_fieldsOf(fake.advertiseConfig), {
          ..._fieldsOf(server),
          'timeoutMs': null,
        });
      });
    }
  });

  group('what the platform answers', () {
    test('a refused start answers the refusal', () async {
      // arrange
      fake.enqueueFault(
        FakeOp.startAdvertising,
        const platform.PlatformAdvertiseDataTooLargeException('too big'),
      );

      // act
      final answer = await advertiser.start(
        AdvertisingAsk(content: AdvertisedContent(name: 'Bluey')),
      );

      // assert
      expect(
        answer,
        const Left<AdvertisingFailure, void>(
          AdvertisingRefused(AdvertisingRefusalReason.dataTooLarge),
        ),
      );
    });

    test('a failed stop answers what the platform threw', () async {
      // arrange
      final error = PlatformException(code: 'bluey-unknown', message: 'boom');
      fake.enqueueFault(FakeOp.stopAdvertising, error);

      // act
      final answer = await advertiser.stop();

      // assert
      expect(
        answer,
        Left<AdvertisingFailure, void>(
          UnexpectedAdvertisingFailure(
            'boom',
            code: 'bluey-unknown',
            cause: error,
          ),
        ),
      );
    });
  });
}

/// The arguments of one `startAdvertising` call, and the ask a server built
/// from them.
final class _Arguments {
  const _Arguments({
    this.name,
    this.services,
    this.manufacturerData,
    this.timeout,
    this.mode,
    this.peerDiscoverable = false,
  });

  final String? name;
  final List<UUID>? services;
  final ManufacturerData? manufacturerData;
  final Duration? timeout;
  final AdvertiseMode? mode;
  final bool peerDiscoverable;

  AdvertisingAsk get ask => AdvertisingAsk(
    content: AdvertisedContent(
      name: name,
      services: services ?? const [],
      supplementaryServices: [if (peerDiscoverable) _control],
      manufacturerData: manufacturerData,
    ),
    mode: mode,
    timeLimit: timeout,
  );
}

Future<platform.PlatformAdvertiseConfig?> _whatTheServerAsks(
  _Arguments arguments,
) async {
  final fake = FakeBlueyPlatform();
  platform.BlueyPlatform.instance = fake;
  final bluey = await Bluey.create();
  final server = bluey.server();
  await server?.startAdvertising(
    name: arguments.name,
    services: arguments.services,
    manufacturerData: arguments.manufacturerData,
    timeout: arguments.timeout,
    mode: arguments.mode,
    peerDiscoverable: arguments.peerDiscoverable,
  );
  final config = fake.advertiseConfig;
  await server?.dispose();
  await bluey.dispose();
  return config;
}

Map<String, Object?> _fieldsOf(platform.PlatformAdvertiseConfig? config) => {
  'name': config?.name,
  'serviceUuids': config?.serviceUuids,
  'scanResponseServiceUuids': config?.scanResponseServiceUuids,
  'manufacturerDataCompanyId': config?.manufacturerDataCompanyId,
  'manufacturerData': config?.manufacturerData,
  'timeoutMs': config?.timeoutMs,
  'mode': config?.mode,
};

class _FakePlatformHarness implements AdvertiserHarness {
  _FakePlatformHarness() {
    fake.cascadeAdapterTeardown = true;
    advertiser = PlatformAdvertiser(fake);
  }

  final fake = FakeBlueyPlatform();

  @override
  late final PlatformAdvertiser advertiser;

  @override
  void failNextStart(
    AdvertisingRefusalReason reason,
  ) => fake.enqueueFault(FakeOp.startAdvertising, switch (reason) {
    AdvertisingRefusalReason.dataTooLarge =>
      const platform.PlatformAdvertiseDataTooLargeException('too big'),
    AdvertisingRefusalReason.notSupported || AdvertisingRefusalReason.unknown =>
      throw UnimplementedError('The platform reports no typed $reason refusal'),
  });

  @override
  void failNextStop() => fake.enqueueFault(
    FakeOp.stopAdvertising,
    PlatformException(code: 'bluey-unknown'),
  );

  @override
  void holdNextStart() => fake.holdNextStartAdvertising();

  @override
  void releaseStart() => fake.releaseHeldStartAdvertising();

  @override
  void outage(RadioOutage outage) => fake.setBluetoothState(switch (outage) {
    RadioOutage.off => platform.BluetoothState.off,
    RadioOutage.unauthorized => platform.BluetoothState.unauthorized,
    RadioOutage.unsupported => platform.BluetoothState.unsupported,
    RadioOutage.unknown => platform.BluetoothState.unknown,
  });

  @override
  AdvertisedContent? get advertising {
    final config = fake.advertiseConfig;
    if (config == null) return null;
    final companyId = config.manufacturerDataCompanyId;
    final bytes = config.manufacturerData;
    return AdvertisedContent(
      name: config.name,
      services: config.serviceUuids.map(UUID.new),
      supplementaryServices: config.scanResponseServiceUuids.map(UUID.new),
      manufacturerData:
          companyId == null || bytes == null
              ? null
              : ManufacturerData(companyId, bytes),
    );
  }
}
