import 'package:bluey/src/features/gatt_server/domain/advertising_failure.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AdvertisingFailure', () {
    test('a refusal equals one of the same reason', () {
      // arrange
      const one = AdvertisingRefused(AdvertisingRefusalReason.dataTooLarge);

      // act
      const same = AdvertisingRefused(AdvertisingRefusalReason.dataTooLarge);

      // assert
      expect(one, same);
      expect(one.hashCode, same.hashCode);
      expect(
        one,
        isNot(const AdvertisingRefused(AdvertisingRefusalReason.unknown)),
      );
    });

    test('says why for every refusal reason', () {
      // arrange
      // act
      final messages =
          AdvertisingRefusalReason.values
              .map((reason) => AdvertisingRefused(reason).message)
              .toSet();

      // assert
      expect(messages, hasLength(AdvertisingRefusalReason.values.length));
    });

    test('a missing permission equals one of the same permission', () {
      // arrange
      const one = AdvertisingPermissionMissing('BLUETOOTH_ADVERTISE');

      // act
      const same = AdvertisingPermissionMissing('BLUETOOTH_ADVERTISE');

      // assert
      expect(one, same);
      expect(one.hashCode, same.hashCode);
      expect(one, isNot(const AdvertisingPermissionMissing('OTHER')));
      expect(one.message, contains('BLUETOOTH_ADVERTISE'));
    });

    test('an unavailable radio equals another', () {
      // arrange
      const one = AdvertisingRadioUnavailable();

      // act
      const same = AdvertisingRadioUnavailable();

      // assert
      expect(one, same);
      expect(one.hashCode, same.hashCode);
      expect(one.message, isNotEmpty);
    });

    test('an unexpected failure equals one of the same detail, code and '
        'cause', () {
      // arrange
      final cause = Exception('boom');
      final one = UnexpectedAdvertisingFailure('boom', code: 'x', cause: cause);

      // act
      final same = UnexpectedAdvertisingFailure(
        'boom',
        code: 'x',
        cause: cause,
      );

      // assert
      expect(one, same);
      expect(one.hashCode, same.hashCode);
      expect(one, isNot(UnexpectedAdvertisingFailure('boom', cause: cause)));
      expect(one.message, contains('boom'));
    });
  });
}
