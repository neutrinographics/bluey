import 'package:bluey/src/features/gatt_server/domain/advertised_content.dart';
import 'package:bluey/src/features/gatt_server/domain/advertising_event.dart';
import 'package:bluey/src/features/gatt_server/domain/advertising_phase.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final at = DateTime.utc(2026, 11, 30, 9);
  final later = at.add(const Duration(milliseconds: 1));

  void expectValue(Object one, Object same, Object other) {
    expect(one, same);
    expect(one.hashCode, same.hashCode);
    expect(one, isNot(other));
  }

  group('AdvertisingEvent', () {
    test('each event equals one of the same kind, facts and instant', () {
      // arrange
      final content = AdvertisedContent(name: 'Bluey');

      // act
      // assert
      expectValue(
        AdvertisingBeganStarting(at),
        AdvertisingBeganStarting(at),
        AdvertisingBeganStarting(later),
      );
      expectValue(
        AdvertisingStarted(content, at),
        AdvertisingStarted(content, at),
        AdvertisingStarted(AdvertisedContent(name: 'Other'), at),
      );
      expectValue(
        AdvertisingBeganStopping(at),
        AdvertisingBeganStopping(at),
        AdvertisingBeganStopping(later),
      );
      expectValue(
        AdvertisingStopped(const EndedOnRequest(), at),
        AdvertisingStopped(const EndedOnRequest(), at),
        AdvertisingStopped(const EndedByTimeout(), at),
      );
    });

    test('tells when its input came', () {
      // arrange
      final events = <AdvertisingEvent>[
        AdvertisingBeganStarting(at),
        AdvertisingStarted(AdvertisedContent(), at),
        AdvertisingBeganStopping(at),
        AdvertisingStopped(const EndedOnRequest(), at),
      ];

      // act
      final instants = events.map((event) => event.at).toSet();

      // assert
      expect(instants, {at});
    });
  });
}
