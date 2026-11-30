import '../../features/gatt_server/application/ports/advertising_events.dart';
import '../../features/gatt_server/domain/advertising_event.dart';
import '../../features/gatt_server/domain/advertising_phase.dart';
import '../../shared/application/event_publisher.dart';
import '../../shared/domain/bluey_event.dart';
import 'advertising_events.dart';

/// The source every server's advertising events have always named, so an
/// app filtering `bluey.events` by it keeps finding them.
const _source = 'BlueyServer';

/// Publishes what advertising raised as the events an app reads on
/// `bluey.events`, with the fields and source they always had and the
/// instant the domain stamped as their timestamp.
///
/// Advertising ended by an outage publishes nothing, since an app learns of
/// that from its server turning invalidated.
final class PublishedAdvertisingEvents implements AdvertisingEvents {
  PublishedAdvertisingEvents(this._publisher);

  final EventPublisher _publisher;

  @override
  void raise(AdvertisingEvent event) {
    final published = _publicOf(event);
    if (published != null) _publisher.emit(published);
  }

  static BlueyEvent? _publicOf(AdvertisingEvent event) => switch (event) {
    AdvertisingBeganStarting(:final at) => AdvertisingStartingEvent(
      timestamp: at,
      source: _source,
    ),
    AdvertisingStarted(:final content, :final at) => AdvertisingStartedEvent(
      name: content.name,
      services: content.services,
      timestamp: at,
      source: _source,
    ),
    AdvertisingBeganStopping(:final at) => AdvertisingStoppingEvent(
      timestamp: at,
      source: _source,
    ),
    AdvertisingStopped(end: EndedByRadioOutage()) => null,
    AdvertisingStopped(:final at) => AdvertisingStoppedEvent(
      timestamp: at,
      source: _source,
    ),
  };
}
