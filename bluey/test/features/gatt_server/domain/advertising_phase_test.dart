import 'package:bluey/src/features/gatt_server/domain/advertised_content.dart';
import 'package:bluey/src/features/gatt_server/domain/advertising_ask.dart';
import 'package:bluey/src/features/gatt_server/domain/advertising_failure.dart';
import 'package:bluey/src/features/gatt_server/domain/advertising_phase.dart';
import 'package:bluey/src/shared/domain/radio_outage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final first = AdvertisingAsk(content: AdvertisedContent(name: 'first'));
  final second = AdvertisingAsk(content: AdvertisedContent(name: 'second'));

  void expectValue(Object one, Object same, Object other) {
    expect(one, same);
    expect(one.hashCode, same.hashCode);
    expect(one, isNot(other));
  }

  group('AdvertisingPhase', () {
    test('each phase equals one of the same kind and asks', () {
      // arrange
      // act
      // assert
      expectValue(
        const AdvertisingIdle(),
        const AdvertisingIdle(),
        AdvertisingStarting(first),
      );
      expectValue(
        AdvertisingStarting(first),
        AdvertisingStarting(first),
        AdvertisingStarting(second),
      );
      expectValue(
        AdvertisingOn(first),
        AdvertisingOn(first),
        AdvertisingOn(second),
      );
      expectValue(
        AdvertisingStopping(first, StopCause.request),
        AdvertisingStopping(first, StopCause.request),
        AdvertisingStopping(first, StopCause.timeLimit),
      );
      expectValue(
        AdvertisingReplacing(first, second),
        AdvertisingReplacing(first, second),
        AdvertisingReplacing(second, first),
      );
    });
  });

  group('AdvertisingEnd', () {
    test('each end equals one of the same kind and reason', () {
      // arrange
      const refused = AdvertisingRefused(AdvertisingRefusalReason.unknown);

      // act
      // assert
      expectValue(
        const EndedOnRequest(),
        const EndedOnRequest(),
        const EndedByTimeout(),
      );
      expectValue(
        const EndedByTimeout(),
        const EndedByTimeout(),
        const EndedOnRequest(),
      );
      expectValue(
        const EndedByFailure(refused),
        const EndedByFailure(refused),
        const EndedByFailure(AdvertisingRadioUnavailable()),
      );
      expectValue(
        const EndedByRadioOutage(RadioOutage.off),
        const EndedByRadioOutage(RadioOutage.off),
        const EndedByRadioOutage(RadioOutage.unauthorized),
      );
    });
  });
}
