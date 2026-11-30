import '../../shared/domain/bluey_event.dart';
import '../../shared/domain/uuid.dart';

/// Advertising started.
final class AdvertisingStartedEvent extends BlueyEvent {
  final String? name;
  final List<UUID>? services;

  AdvertisingStartedEvent({
    this.name,
    this.services,
    super.timestamp,
    super.source,
  });

  @override
  String toString() {
    final n = name != null ? ' as "$name"' : '';
    return '[Server] Advertising started$n';
  }
}

/// Emitted when `Server.startAdvertising` is called and the
/// platform-side start is now in flight. Followed by
/// [AdvertisingStartedEvent] when the platform confirms.
final class AdvertisingStartingEvent extends BlueyEvent {
  AdvertisingStartingEvent({super.timestamp, super.source});

  @override
  String toString() => '[Server] Advertising starting';
}

/// Advertising stopped.
final class AdvertisingStoppedEvent extends BlueyEvent {
  AdvertisingStoppedEvent({super.timestamp, super.source});

  @override
  String toString() => '[Server] Advertising stopped';
}

/// Emitted when `Server.stopAdvertising` is called and the
/// platform-side stop is now in flight. Followed by
/// [AdvertisingStoppedEvent] when the platform confirms.
final class AdvertisingStoppingEvent extends BlueyEvent {
  AdvertisingStoppingEvent({super.timestamp, super.source});

  @override
  String toString() => '[Server] Advertising stopping';
}
