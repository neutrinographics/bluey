import '../../features/gatt_server/domain/advertising_phase.dart';
import '../../gatt_server/advertising_state.dart';

/// The state an app reads for advertising in [phase], so GATT Server can
/// grow words of its own while every app keeps reading the states it always
/// has.
///
/// A replace reads as stopping while the old content is being stopped; it
/// then reads as starting, as any start does. Only a server's own outage
/// makes it invalidated, which is the server's to say.
AdvertisingState advertisingStateOf(AdvertisingPhase phase) => switch (phase) {
  AdvertisingIdle() => AdvertisingState.idle,
  AdvertisingStarting() => AdvertisingState.starting,
  AdvertisingOn() => AdvertisingState.advertising,
  AdvertisingStopping() || AdvertisingReplacing() => AdvertisingState.stopping,
};
