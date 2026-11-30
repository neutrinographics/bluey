import 'package:bluey/src/api/gatt_server/advertising_event_translation.dart';
import 'package:bluey/src/api/gatt_server/advertising_events.dart';
import 'package:bluey/src/features/gatt_server/domain/advertised_content.dart';
import 'package:bluey/src/features/gatt_server/domain/advertising_event.dart';
import 'package:bluey/src/features/gatt_server/domain/advertising_failure.dart';
import 'package:bluey/src/features/gatt_server/domain/advertising_phase.dart';
import 'package:bluey/src/shared/domain/radio_outage.dart';
import 'package:bluey/src/shared/domain/uuid.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fixtures/shared/application/recording_event_publisher.dart';

final at = DateTime.utc(2026, 11, 30, 10);
final battery = UUID.short(0x180F);

void main() {
  group('PublishedAdvertisingEvents', () {
    test('advertising that began starting is an AdvertisingStartingEvent', () {
      // arrange
      final publisher = RecordingEventPublisher();

      // act
      PublishedAdvertisingEvents(publisher).raise(AdvertisingBeganStarting(at));

      // assert
      final event = publisher.events.single as AdvertisingStartingEvent;
      expect(event.source, 'BlueyServer');
      expect(event.timestamp, at);
    });

    test('advertising that started is an AdvertisingStartedEvent naming its '
        'content', () {
      // arrange
      final publisher = RecordingEventPublisher();
      final content = AdvertisedContent(name: 'Mine', services: [battery]);

      // act
      PublishedAdvertisingEvents(
        publisher,
      ).raise(AdvertisingStarted(content, at));

      // assert
      final event = publisher.events.single as AdvertisingStartedEvent;
      expect(event.name, 'Mine');
      expect(event.services, [battery]);
      expect(event.source, 'BlueyServer');
      expect(event.timestamp, at);
    });

    test('advertising that began stopping is an AdvertisingStoppingEvent', () {
      // arrange
      final publisher = RecordingEventPublisher();

      // act
      PublishedAdvertisingEvents(publisher).raise(AdvertisingBeganStopping(at));

      // assert
      final event = publisher.events.single as AdvertisingStoppingEvent;
      expect(event.source, 'BlueyServer');
      expect(event.timestamp, at);
    });

    // (name, end)
    final published = <(String, AdvertisingEnd)>[
      ('on request', const EndedOnRequest()),
      ('by its time limit', const EndedByTimeout()),
      (
        'by a failed start',
        const EndedByFailure(AdvertisingRadioUnavailable()),
      ),
    ];

    for (final (name, end) in published) {
      test('advertising stopped $name is an AdvertisingStoppedEvent', () {
        // arrange
        final publisher = RecordingEventPublisher();

        // act
        PublishedAdvertisingEvents(
          publisher,
        ).raise(AdvertisingStopped(end, at));

        // assert
        final event = publisher.events.single as AdvertisingStoppedEvent;
        expect(event.source, 'BlueyServer');
        expect(event.timestamp, at);
      });
    }

    test('advertising stopped by an outage publishes nothing, since the '
        'server turning invalidated says it', () {
      // arrange
      final publisher = RecordingEventPublisher();

      // act
      PublishedAdvertisingEvents(publisher).raise(
        AdvertisingStopped(const EndedByRadioOutage(RadioOutage.off), at),
      );

      // assert
      expect(publisher.events, isEmpty);
    });
  });
}
