import 'package:bluey/src/api/gatt_server/advertising_assembly.dart';
import 'package:bluey/src/api/gatt_server/advertising_events.dart';
import 'package:bluey/src/features/gatt_server/domain/advertised_content.dart';
import 'package:bluey/src/features/gatt_server/domain/advertising_ask.dart';
import 'package:bluey/src/features/gatt_server/domain/advertising_failure.dart';
import 'package:bluey/src/features/gatt_server/domain/advertising_phase.dart';
import 'package:bluey/src/gatt_server/advertising_state.dart';
import 'package:bluey/src/shared/exceptions.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fixtures/features/gatt_server/application/ports/in_memory_advertiser.dart';
import '../../fixtures/shared/application/recording_event_publisher.dart';
import '../../fixtures/shared/application/recording_log.dart';

final now = DateTime.utc(2026, 11, 30, 9);
final ask = AdvertisingAsk(content: AdvertisedContent(name: 'Mine'));

void main() {
  late InMemoryAdvertiser advertiser;
  late RecordingEventPublisher publisher;
  late AdvertisingAssembly assembly;

  setUp(() {
    advertiser = InMemoryAdvertiser();
    publisher = RecordingEventPublisher();
    assembly = AdvertisingAssembly(
      advertiser: advertiser,
      publisher: publisher,
      log: RecordingLog(),
      now: () => now,
    );
  });

  test('its one session publishes what advertising raised, stamped by its '
      'clock', () async {
    // act
    await assembly.session.start(ask);

    // assert
    expect(advertiser.advertising, ask.content);
    expect(publisher.events.map((e) => e.runtimeType), [
      AdvertisingStartingEvent,
      AdvertisingStartedEvent,
    ]);
    expect(publisher.events.map((e) => e.timestamp), everyElement(now));
  });

  test('hands out the edge\'s translation of a phase', () {
    // act
    final state = assembly.stateOf(AdvertisingOn(ask));

    // assert
    expect(state, AdvertisingState.advertising);
  });

  test('hands out the edge\'s translation of a failure', () {
    // act
    final exception = assembly.failureAsException(
      const AdvertisingRefused(AdvertisingRefusalReason.dataTooLarge),
    );

    // assert
    expect(
      exception,
      isA<AdvertisingException>().having(
        (e) => e.reason,
        'reason',
        AdvertisingFailureReason.dataTooBig,
      ),
    );
  });

  group('dispose', () {
    test('stops the radio a server left advertising', () async {
      // arrange
      final session = assembly.session;
      await session.start(ask);

      // act
      await assembly.dispose();

      // assert
      expect(advertiser.advertising, isNull);
      expect(session.phase, const AdvertisingIdle());
    });

    test('hands out its session to no new server afterwards', () async {
      // act
      await assembly.dispose();

      // assert
      expect(() => assembly.session, throwsStateError);
    });

    test('takes no new start afterwards', () async {
      // arrange
      final session = assembly.session;

      // act
      await assembly.dispose();

      // assert
      expect(() => session.start(ask), throwsStateError);
    });
  });
}
