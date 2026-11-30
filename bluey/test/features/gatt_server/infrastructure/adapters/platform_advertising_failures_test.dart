import 'package:bluey/src/features/gatt_server/domain/advertising_failure.dart';
import 'package:bluey/src/features/gatt_server/infrastructure/adapters/platform_advertising_failures.dart';
import 'package:bluey_platform_interface/bluey_platform_interface.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('advertisingFailureFrom', () {
    test('data too large is a refusal for data too large', () {
      // arrange
      const error = PlatformAdvertiseDataTooLargeException('too big');

      // act
      final failure = advertisingFailureFrom(error);

      // assert
      expect(
        failure,
        const AdvertisingRefused(AdvertisingRefusalReason.dataTooLarge),
      );
    });

    test('a missing permission is advertising lacking it', () {
      // arrange
      const error = PlatformPermissionDeniedException(
        'startAdvertising',
        permission: 'BLUETOOTH_ADVERTISE',
      );

      // act
      final failure = advertisingFailureFrom(error);

      // assert
      expect(
        failure,
        const AdvertisingPermissionMissing('BLUETOOTH_ADVERTISE'),
      );
    });

    test('an unavailable adapter is the radio being unavailable', () {
      // arrange
      const error = PlatformBluetoothUnavailableException();

      // act
      final failure = advertisingFailureFrom(error);

      // assert
      expect(failure, const AdvertisingRadioUnavailable());
    });

    test('anything else keeps its detail, code and cause', () {
      // arrange
      final error = PlatformException(code: 'bluey-unknown', message: 'boom');

      // act
      final failure = advertisingFailureFrom(error);

      // assert
      expect(
        failure,
        UnexpectedAdvertisingFailure(
          'boom',
          code: 'bluey-unknown',
          cause: error,
        ),
      );
    });
  });
}
