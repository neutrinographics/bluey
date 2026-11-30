import 'dart:typed_data';

import 'package:bluey/src/features/gatt_server/domain/advertise_mode.dart';
import 'package:bluey/src/features/gatt_server/domain/advertised_content.dart';
import 'package:bluey/src/features/gatt_server/domain/advertising_ask.dart';
import 'package:bluey/src/shared/domain/manufacturer_data.dart';
import 'package:bluey/src/shared/domain/uuid.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final heartRate = UUID.short(0x180D);
  final battery = UUID.short(0x180F);

  AdvertisedContent content({
    String? name = 'Bluey',
    List<UUID>? services,
    List<UUID> supplementary = const [],
    ManufacturerData? data,
  }) => AdvertisedContent(
    name: name,
    services: services ?? [heartRate, battery],
    supplementaryServices: supplementary,
    manufacturerData: data,
  );

  group('AdvertisingAsk', () {
    test('equals an ask of the same content, mode and time limit', () {
      // arrange
      const limit = Duration(seconds: 30);
      AdvertisingAsk make() => AdvertisingAsk(
        content: content(),
        mode: AdvertiseMode.balanced,
        timeLimit: limit,
      );

      // act
      final one = make();
      final same = make();

      // assert
      expect(one, same);
      expect(one.hashCode, same.hashCode);
      expect(one, isNot(AdvertisingAsk(content: content())));
    });

    test('advertises the same across different time limits', () {
      // arrange
      final one = AdvertisingAsk(
        content: content(),
        mode: AdvertiseMode.lowPower,
        timeLimit: const Duration(seconds: 5),
      );

      // act
      final other = AdvertisingAsk(
        content: content(),
        mode: AdvertiseMode.lowPower,
      );

      // assert
      expect(one.advertisesTheSameAs(other), isTrue);
      expect(other.advertisesTheSameAs(one), isTrue);
    });

    test('advertises otherwise when the content or mode differs', () {
      // arrange
      final base = AdvertisingAsk(
        content: content(),
        mode: AdvertiseMode.lowPower,
      );

      // act
      final others = [
        AdvertisingAsk(content: content(name: 'Other'), mode: base.mode),
        AdvertisingAsk(
          content: content(services: [battery, heartRate]),
          mode: base.mode,
        ),
        AdvertisingAsk(
          content: content(supplementary: [UUID.short(0x1810)]),
          mode: base.mode,
        ),
        AdvertisingAsk(
          content: content(
            data: ManufacturerData(0x004C, Uint8List.fromList([1])),
          ),
          mode: base.mode,
        ),
        AdvertisingAsk(content: content(), mode: AdvertiseMode.lowLatency),
        AdvertisingAsk(content: content()),
      ];

      // assert
      for (final other in others) {
        expect(base.advertisesTheSameAs(other), isFalse);
      }
    });
  });
}
