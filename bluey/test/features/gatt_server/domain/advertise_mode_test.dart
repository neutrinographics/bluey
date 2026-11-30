import 'package:bluey/src/features/gatt_server/domain/advertise_mode.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AdvertiseMode', () {
    test('offers the three intervals Android advertises at', () {
      // arrange
      // act
      const modes = AdvertiseMode.values;

      // assert
      expect(modes, [
        AdvertiseMode.lowPower,
        AdvertiseMode.balanced,
        AdvertiseMode.lowLatency,
      ]);
    });
  });
}
