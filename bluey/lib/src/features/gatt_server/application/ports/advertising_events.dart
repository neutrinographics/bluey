import '../../domain/advertising_event.dart';

/// Where GATT Server's application layer hands the events its advertising
/// raised, so publishing them stays the edge's business and the domain never
/// learns who listens.
abstract interface class AdvertisingEvents {
  void raise(AdvertisingEvent event);
}
