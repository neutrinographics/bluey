import 'package:bluey/src/features/gatt_server/application/ports/advertiser.dart';
import 'package:bluey/src/features/gatt_server/domain/advertise_mode.dart';
import 'package:bluey/src/features/gatt_server/domain/advertised_content.dart';
import 'package:bluey/src/features/gatt_server/domain/advertising_ask.dart';
import 'package:bluey/src/features/gatt_server/domain/advertising_failure.dart';
import 'package:bluey/src/shared/domain/either.dart';
import 'package:bluey/src/shared/domain/radio_outage.dart';
import 'package:flutter_test/flutter_test.dart';

/// What a run of [advertiserContract] needs from the [Advertiser] it holds to
/// account: a way to put the radio into each situation the contract describes.
///
/// The in-memory double is its own harness; the platform adapter's harness
/// drives `FakeBlueyPlatform`, so both are held to the same promises.
abstract class AdvertiserHarness {
  /// The port under contract.
  Advertiser get advertiser;

  /// Makes the next start be refused for [reason].
  void failNextStart(AdvertisingRefusalReason reason);

  /// Makes the next stop fail.
  void failNextStop();

  /// Makes the next start settle only when [releaseStart] is called.
  void holdNextStart();

  /// Lets a held start settle.
  void releaseStart();

  /// The adapter leaves `on` for [outage].
  void outage(RadioOutage outage);

  /// What the radio advertises, or null when it advertises nothing.
  AdvertisedContent? get advertising;
}

final _ask = AdvertisingAsk(
  content: AdvertisedContent(name: 'Bluey'),
  mode: AdvertiseMode.balanced,
);

/// The promises every [Advertiser] keeps, which the application layer's units
/// are written against, so a unit tested over the double behaves the same
/// over the platform.
///
/// It never starts while advertising: the session replaces content by
/// stopping, then starting.
void advertiserContract(String name, AdvertiserHarness Function() create) {
  group(name, () {
    late AdvertiserHarness h;

    setUp(() => h = create());

    test('start answers success and the ask is advertised', () async {
      // arrange
      // (the radio advertises nothing)

      // act
      final answer = await h.advertiser.start(_ask);

      // assert
      expect(answer, const Right<AdvertisingFailure, void>(null));
      expect(h.advertising, _ask.content);
    });

    test('a refused start answers why and nothing is advertised', () async {
      // arrange
      h.failNextStart(AdvertisingRefusalReason.dataTooLarge);

      // act
      final answer = await h.advertiser.start(_ask);

      // assert
      expect(
        answer,
        const Left<AdvertisingFailure, void>(
          AdvertisingRefused(AdvertisingRefusalReason.dataTooLarge),
        ),
      );
      expect(h.advertising, isNull);
    });

    test('stop answers success and nothing is advertised', () async {
      // arrange
      await h.advertiser.start(_ask);

      // act
      final answer = await h.advertiser.stop();

      // assert
      expect(answer, const Right<AdvertisingFailure, void>(null));
      expect(h.advertising, isNull);
    });

    test('a failed stop answers why and the ask is still advertised', () async {
      // arrange
      await h.advertiser.start(_ask);
      h.failNextStop();

      // act
      final answer = await h.advertiser.stop();

      // assert
      expect(answer, isA<Left<AdvertisingFailure, void>>());
      expect(h.advertising, _ask.content);
    });

    test('stop with nothing advertised answers success', () async {
      // arrange
      // (the radio advertises nothing)

      // act
      final answer = await h.advertiser.stop();

      // assert
      expect(answer, const Right<AdvertisingFailure, void>(null));
      expect(h.advertising, isNull);
    });

    test('a held start does not answer until it is released', () async {
      // arrange
      h.holdNextStart();
      var answered = false;
      final start = h.advertiser.start(_ask).then((answer) {
        answered = true;
        return answer;
      });

      // act
      await pumpEventQueue();
      final answeredWhileHeld = answered;
      h.releaseStart();

      // assert
      expect(answeredWhileHeld, isFalse);
      expect(await start, const Right<AdvertisingFailure, void>(null));
      expect(h.advertising, _ask.content);
    });

    test(
      'an outage arrives on outages and nothing is advertised after it',
      () async {
        // arrange
        await h.advertiser.start(_ask);
        final heard = <RadioOutage>[];
        final subscription = h.advertiser.outages.listen(heard.add);

        // act
        h.outage(RadioOutage.off);
        await pumpEventQueue();

        // assert
        expect(heard, [RadioOutage.off]);
        expect(h.advertising, isNull);
        await subscription.cancel();
      },
    );
  });
}
