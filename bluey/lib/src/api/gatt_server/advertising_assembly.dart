import '../../features/gatt_server/application/advertising_session.dart';
import '../../features/gatt_server/application/ports/advertiser.dart';
import '../../features/gatt_server/domain/advertising_failure.dart';
import '../../features/gatt_server/domain/advertising_phase.dart';
import '../../gatt_server/advertising_state.dart';
import '../../shared/application/event_publisher.dart';
import '../../shared/application/log.dart';
import '../../shared/application/now.dart';
import '../../shared/exceptions.dart';
import 'advertising_event_translation.dart';
import 'advertising_failure_translation.dart';
import 'advertising_state_translation.dart';

/// Advertising as the edge hands it out: one session per `Bluey`, over the
/// [Advertiser] the composition root hands it, and the two translations
/// every server reads it through.
///
/// Every server shares the one session, so what the radio advertises, and
/// the state each server reads, is the same whichever server asked last.
final class AdvertisingAssembly {
  /// Builds advertising over [advertiser], announcing its events on
  /// [publisher] stamped by [now].
  AdvertisingAssembly({
    required Advertiser advertiser,
    required EventPublisher publisher,
    required Log log,
    required Now now,
  }) : _session = AdvertisingSession(
         advertiser: advertiser,
         events: PublishedAdvertisingEvents(publisher),
         log: log,
         now: now,
       );

  final AdvertisingSession _session;
  bool _disposed = false;

  /// The one session every server of a `Bluey` asks. A [StateError] once
  /// this is disposed, so a disposed `Bluey` hands out no server at all
  /// rather than one whose first start fails.
  AdvertisingSession get session {
    if (_disposed) throw StateError('Advertising is disposed.');
    return _session;
  }

  /// The state an app reads for a phase.
  AdvertisingState Function(AdvertisingPhase) get stateOf => advertisingStateOf;

  /// The exception an app gets for a failure.
  BlueyException Function(AdvertisingFailure) get failureAsException =>
      advertisingFailureAsException;

  /// Stops the radio if a server left it advertising, and answers once it
  /// has, so a disposed `Bluey` leaves nothing on the air.
  Future<void> dispose() {
    _disposed = true;
    return _session.dispose();
  }
}
