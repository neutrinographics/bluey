import 'package:bluey/src/features/gatt_server/application/ports/advertising_events.dart';
import 'package:bluey/src/features/gatt_server/domain/advertising_event.dart';

/// Keeps every event raised, in order, so a test reads what was published.
class RecordingAdvertisingEvents implements AdvertisingEvents {
  final List<AdvertisingEvent> _raised = [];

  List<AdvertisingEvent> get raised => List.unmodifiable(_raised);

  /// Called with each event as it is raised, synchronously, so a test can
  /// act from inside a step the way a synchronous listener would.
  void Function(AdvertisingEvent event)? whenRaised;

  @override
  void raise(AdvertisingEvent event) {
    _raised.add(event);
    whenRaised?.call(event);
  }
}
