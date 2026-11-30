import '../../../../shared/domain/either.dart';
import '../../../../shared/domain/radio_outage.dart';
import '../../domain/advertising_ask.dart';
import '../../domain/advertising_failure.dart';

/// The one way GATT Server's application layer reaches the radio's
/// advertising, so a session can be run over a double and over the platform
/// alike, and never learn the platform's words.
///
/// The radio advertises at most one thing. A caller never starts while it
/// advertises: replacing what is advertised is a stop, then a start.
abstract interface class Advertiser {
  /// Starts advertising [ask]; it runs until stopped, since the time limit is
  /// the caller's to keep.
  Future<Either<AdvertisingFailure, void>> start(AdvertisingAsk ask);

  /// Stops advertising. Stopping when nothing is advertised succeeds, so a
  /// caller never has to know whether the radio already stopped.
  Future<Either<AdvertisingFailure, void>> stop();

  /// Each time the adapter leaves `on`, which ends advertising, for any
  /// number of listeners.
  Stream<RadioOutage> get outages;
}
