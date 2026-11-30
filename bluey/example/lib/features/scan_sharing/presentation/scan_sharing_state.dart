import 'package:bluey/bluey.dart';

/// The two scanners the check runs side by side.
enum Lane {
  /// Asks for every device, as an app's own scan usually does.
  everything,

  /// Asks only for Bluey servers, so it overlaps the other lane's scan.
  blueyServers,
}

/// What one scanner has seen since it last started.
class LaneState {
  const LaneState({
    this.scanState = ScanState.stopped,
    this.results = 0,
    this.devices = const {},
    this.error,
  });

  final ScanState scanState;

  /// Every result heard, so a person sees a lane still receiving.
  final int results;
  final Set<String> devices;
  final String? error;

  bool get isRunning =>
      scanState == ScanState.starting || scanState == ScanState.scanning;

  LaneState copyWith({
    ScanState? scanState,
    int? results,
    Set<String>? devices,
    String? error,
  }) => LaneState(
    scanState: scanState ?? this.scanState,
    results: results ?? this.results,
    devices: devices ?? this.devices,
    error: error,
  );
}

/// Where the search for peers stands.
sealed class PeerSearch {
  const PeerSearch();
}

final class NotSearched extends PeerSearch {
  const NotSearched();
}

final class Searching extends PeerSearch {
  const Searching();
}

final class PeersFound extends PeerSearch {
  const PeersFound(this.peers);
  final List<ServerId> peers;
}

final class SearchFailed extends PeerSearch {
  const SearchFailed(this.message);
  final String message;
}

class ScanSharingState {
  const ScanSharingState({
    this.lanes = const {
      Lane.everything: LaneState(),
      Lane.blueyServers: LaneState(),
    },
    this.peers = const NotSearched(),
  });

  final Map<Lane, LaneState> lanes;
  final PeerSearch peers;

  LaneState lane(Lane lane) => lanes[lane]!;

  ScanSharingState withLane(Lane lane, LaneState state) =>
      ScanSharingState(lanes: {...lanes, lane: state}, peers: peers);

  ScanSharingState withPeers(PeerSearch peers) =>
      ScanSharingState(lanes: lanes, peers: peers);
}
