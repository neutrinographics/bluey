import 'dart:async';

import 'package:bluey/src/features/gatt_server/application/ports/advertiser.dart';
import 'package:bluey/src/features/gatt_server/domain/advertised_content.dart';
import 'package:bluey/src/features/gatt_server/domain/advertising_ask.dart';
import 'package:bluey/src/features/gatt_server/domain/advertising_failure.dart';
import 'package:bluey/src/shared/domain/either.dart';
import 'package:bluey/src/shared/domain/radio_outage.dart';

import 'advertiser_contract.dart';

/// A radio in memory, so GATT Server's application units can be tested
/// against [Advertiser] without a platform.
///
/// It is its own [AdvertiserHarness], and adds counts of what was asked of it.
class InMemoryAdvertiser implements Advertiser, AdvertiserHarness {
  /// With [outagesAtOnce], an outage reaches its listeners inside the call
  /// that reports it, so a test can raise one in the middle of a step.
  InMemoryAdvertiser({bool outagesAtOnce = false})
    : _outages = StreamController<RadioOutage>.broadcast(sync: outagesAtOnce);

  final StreamController<RadioOutage> _outages;
  final List<AdvertisingAsk> _asks = [];
  AdvertisedContent? _advertising;
  int _stopsAsked = 0;
  AdvertisingRefusalReason? _refuseNextStart;
  bool _failNextStop = false;
  bool _holdNextStart = false;
  Completer<void>? _heldStart;
  bool _holdNextStop = false;
  Completer<void>? _heldStop;
  int _outagesSeen = 0;

  /// How many times a start was asked for.
  int get startsAsked => _asks.length;

  /// How many times a stop was asked for.
  int get stopsAsked => _stopsAsked;

  /// Every ask a start was asked for, in order.
  List<AdvertisingAsk> get asks => List.unmodifiable(_asks);

  @override
  Advertiser get advertiser => this;

  @override
  AdvertisedContent? get advertising => _advertising;

  @override
  Future<Either<AdvertisingFailure, void>> start(AdvertisingAsk ask) async {
    _asks.add(ask);
    if (_holdNextStart) {
      _holdNextStart = false;
      final outagesBefore = _outagesSeen;
      final held = _heldStart = Completer<void>();
      await held.future;
      if (_outagesSeen != outagesBefore) {
        return const Left(AdvertisingRadioUnavailable());
      }
    }
    final refusal = _refuseNextStart;
    if (refusal != null) {
      _refuseNextStart = null;
      return Left(AdvertisingRefused(refusal));
    }
    _advertising = ask.content;
    return const Right(null);
  }

  @override
  Future<Either<AdvertisingFailure, void>> stop() async {
    _stopsAsked++;
    if (_holdNextStop) {
      _holdNextStop = false;
      final held = _heldStop = Completer<void>();
      await held.future;
    }
    if (_failNextStop) {
      _failNextStop = false;
      return const Left(
        UnexpectedAdvertisingFailure(
          'the radio did not stop',
          cause: 'in memory',
        ),
      );
    }
    _advertising = null;
    return const Right(null);
  }

  @override
  Stream<RadioOutage> get outages => _outages.stream;

  @override
  void failNextStart(AdvertisingRefusalReason reason) =>
      _refuseNextStart = reason;

  @override
  void failNextStop() => _failNextStop = true;

  /// The next stop does not answer until [releaseStop], so a test can act
  /// while it is in flight.
  void holdNextStop() => _holdNextStop = true;

  /// Lets the held stop answer.
  void releaseStop() {
    _heldStop?.complete();
    _heldStop = null;
  }

  @override
  void holdNextStart() => _holdNextStart = true;

  @override
  void releaseStart() {
    _heldStart?.complete();
    _heldStart = null;
  }

  /// A start held across it settles as refused, as a radio that went away
  /// does not go on to advertise.
  @override
  void outage(RadioOutage outage) {
    _outagesSeen++;
    _advertising = null;
    _outages.add(outage);
  }
}
