import 'dart:async';

import 'package:bluey/bluey.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../domain/scan_sharing_repository.dart';
import 'scan_sharing_state.dart';

/// Runs two scanners and a peer search side by side, so a person can see on
/// a phone that they share the radio instead of replacing each other's scan.
class ScanSharingCubit extends Cubit<ScanSharingState> {
  ScanSharingCubit(this._repository) : super(const ScanSharingState());

  final ScanSharingRepository _repository;
  final Map<Lane, Scanner> _scanners = {};
  final Map<Lane, StreamSubscription<ScanState>> _states = {};
  final Map<Lane, StreamSubscription<ScanResult>> _results = {};

  /// Starts [lane]'s scan afresh, leaving the other lane as it is.
  void start(Lane lane) {
    final scanner = _scannerOf(lane);
    unawaited(_results.remove(lane)?.cancel());
    _update(lane, const LaneState());
    _results[lane] = scanner
        .scan(services: _servicesOf(lane))
        .listen(
          (result) => _update(
            lane,
            _laneOf(lane).copyWith(
              results: _laneOf(lane).results + 1,
              devices: {..._laneOf(lane).devices, result.device.address.value},
            ),
          ),
          onError:
              (Object error) =>
                  _update(lane, _laneOf(lane).copyWith(error: '$error')),
        );
  }

  /// Stops [lane]'s scan alone.
  Future<void> stop(Lane lane) async => _results.remove(lane)?.cancel();

  /// Looks for Bluey peers while whatever lanes are running keep running.
  Future<void> findPeers() async {
    emit(state.withPeers(const Searching()));
    try {
      final peers = await _repository.findPeers();
      if (!isClosed) emit(state.withPeers(PeersFound(peers)));
    } on Object catch (error) {
      if (!isClosed) emit(state.withPeers(SearchFailed('$error')));
    }
  }

  Scanner _scannerOf(Lane lane) => _scanners.putIfAbsent(lane, () {
    final scanner = _repository.openScanner();
    _states[lane] = scanner.stateChanges.listen(
      (scanState) =>
          _update(lane, _laneOf(lane).copyWith(scanState: scanState)),
    );
    return scanner;
  });

  LaneState _laneOf(Lane lane) => state.lane(lane);

  void _update(Lane lane, LaneState next) {
    if (!isClosed) emit(state.withLane(lane, next));
  }

  List<UUID>? _servicesOf(Lane lane) => switch (lane) {
    Lane.everything => null,
    Lane.blueyServers => [blueyControlService],
  };

  @override
  Future<void> close() async {
    for (final subscription in [..._results.values, ..._states.values]) {
      await subscription.cancel();
    }
    for (final scanner in _scanners.values) {
      scanner.dispose();
    }
    return super.close();
  }
}
