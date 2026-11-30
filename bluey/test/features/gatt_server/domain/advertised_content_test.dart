import 'dart:typed_data';

import 'package:bluey/src/features/gatt_server/domain/advertised_content.dart';
import 'package:bluey/src/shared/domain/manufacturer_data.dart';
import 'package:bluey/src/shared/domain/uuid.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final heartRate = UUID.short(0x180D);
  final battery = UUID.short(0x180F);
  const control = 'A1B2C3D4-0000-1000-8000-00805F9B34FB';

  group('AdvertisedContent', () {
    test('keeps the listed services in the order given, once each', () {
      // arrange
      final services = [battery, heartRate, battery];

      // act
      final content = AdvertisedContent(services: services);

      // assert
      expect(content.services, [battery, heartRate]);
    });

    test('drops a supplementary service that is also listed', () {
      // arrange
      final listed = UUID(control.toLowerCase());
      final supplementary = UUID(control);

      // act
      final content = AdvertisedContent(
        services: [listed],
        supplementaryServices: [supplementary, battery],
      );

      // assert
      expect(content.services, [listed]);
      expect(content.supplementaryServices, {battery});
    });

    test('cannot be changed through what it hands out', () {
      // arrange
      final content = AdvertisedContent(
        services: [heartRate],
        supplementaryServices: [battery],
      );

      // act
      void addService() => content.services.add(battery);
      void addSupplementary() => content.supplementaryServices.add(heartRate);

      // assert
      expect(addService, throwsUnsupportedError);
      expect(addSupplementary, throwsUnsupportedError);
    });

    test('keeps the manufacturer bytes it was given, whatever the caller '
        'later writes to them', () {
      // arrange
      final bytes = Uint8List.fromList([1, 2, 3]);
      final content = AdvertisedContent(
        manufacturerData: ManufacturerData(ManufacturerData.apple, bytes),
      );

      // act
      bytes[0] = 9;

      // assert
      expect(content.manufacturerData!.data, [1, 2, 3]);
      expect(
        content,
        isNot(
          AdvertisedContent(
            manufacturerData: ManufacturerData(ManufacturerData.apple, bytes),
          ),
        ),
      );
    });

    test('cannot have its manufacturer bytes changed through what it hands '
        'out', () {
      // arrange
      final content = AdvertisedContent(
        manufacturerData: ManufacturerData(
          ManufacturerData.apple,
          Uint8List.fromList([1, 2, 3]),
        ),
      );

      // act
      void write() => content.manufacturerData!.data[0] = 9;

      // assert
      expect(write, throwsUnsupportedError);
    });

    test('advertises nothing when given nothing', () {
      // arrange
      // act
      final content = AdvertisedContent();

      // assert
      expect(content.name, isNull);
      expect(content.services, isEmpty);
      expect(content.supplementaryServices, isEmpty);
      expect(content.manufacturerData, isNull);
    });

    test('equals content of the same name, services and data', () {
      // arrange
      AdvertisedContent make() => AdvertisedContent(
        name: 'Bluey',
        services: [heartRate],
        supplementaryServices: [battery],
        manufacturerData: ManufacturerData(0x004C, Uint8List.fromList([1, 2])),
      );

      // act
      final one = make();
      final same = make();

      // assert
      expect(one, same);
      expect(one.hashCode, same.hashCode);
    });

    test('differs by name, service order, supplementary set or data', () {
      // arrange
      final base = AdvertisedContent(
        name: 'Bluey',
        services: [heartRate, battery],
      );

      // act
      final others = [
        AdvertisedContent(name: 'Other', services: [heartRate, battery]),
        AdvertisedContent(name: 'Bluey', services: [battery, heartRate]),
        AdvertisedContent(
          name: 'Bluey',
          services: [heartRate, battery],
          supplementaryServices: [UUID(control)],
        ),
        AdvertisedContent(
          name: 'Bluey',
          services: [heartRate, battery],
          manufacturerData: ManufacturerData(0x004C, Uint8List(0)),
        ),
      ];

      // assert
      for (final other in others) {
        expect(base, isNot(other));
      }
    });

    test('equals whatever the order of its supplementary services', () {
      // arrange
      final controlUuid = UUID(control);

      // act
      final one = AdvertisedContent(
        supplementaryServices: [battery, controlUuid],
      );
      final other = AdvertisedContent(
        supplementaryServices: [controlUuid, battery],
      );

      // assert
      expect(one, other);
      expect(one.hashCode, other.hashCode);
    });
  });
}
