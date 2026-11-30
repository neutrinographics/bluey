import 'package:bluey/src/api/gatt_server/advertising_failure_translation.dart';
import 'package:bluey/src/features/gatt_server/domain/advertising_failure.dart';
import 'package:bluey/src/shared/exceptions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('advertisingFailureAsException', () {
    // (refusal, the reason an app reads)
    final refusals = <(AdvertisingRefusalReason, AdvertisingFailureReason)>[
      (
        AdvertisingRefusalReason.dataTooLarge,
        AdvertisingFailureReason.dataTooBig,
      ),
      (
        AdvertisingRefusalReason.notSupported,
        AdvertisingFailureReason.notSupported,
      ),
      (AdvertisingRefusalReason.unknown, AdvertisingFailureReason.unknown),
    ];

    for (final (refusal, reason) in refusals) {
      test('a refusal for ${refusal.name} is an AdvertisingException of '
          '${reason.name}', () {
        // arrange
        final failure = AdvertisingRefused(refusal);

        // act
        final exception = advertisingFailureAsException(failure);

        // assert
        expect(
          exception,
          isA<AdvertisingException>().having((e) => e.reason, 'reason', reason),
        );
      });
    }

    test('a missing permission is a PermissionDeniedException', () {
      // arrange
      const failure = AdvertisingPermissionMissing('BLUETOOTH_ADVERTISE');

      // act
      final exception = advertisingFailureAsException(failure);

      // assert
      expect(
        exception,
        isA<PermissionDeniedException>().having(
          (e) => e.permissions,
          'permissions',
          ['BLUETOOTH_ADVERTISE'],
        ),
      );
    });

    test('an unavailable radio is a BluetoothUnavailableException', () {
      // arrange
      const failure = AdvertisingRadioUnavailable();

      // act
      final exception = advertisingFailureAsException(failure);

      // assert
      expect(exception, isA<BluetoothUnavailableException>());
    });

    test('an unexpected failure is a BlueyPlatformException keeping its '
        'detail, code and cause', () {
      // arrange
      final cause = StateError('native');
      final failure = UnexpectedAdvertisingFailure(
        'native',
        code: 'bluey-unknown',
        cause: cause,
      );

      // act
      final exception = advertisingFailureAsException(failure);

      // assert
      expect(
        exception,
        isA<BlueyPlatformException>()
            .having((e) => e.message, 'message', 'native')
            .having((e) => e.code, 'code', 'bluey-unknown')
            .having((e) => e.cause, 'cause', cause),
      );
    });
  });
}
