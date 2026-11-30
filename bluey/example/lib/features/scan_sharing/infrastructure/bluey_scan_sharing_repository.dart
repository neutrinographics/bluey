import 'package:bluey/bluey.dart';

import '../domain/scan_sharing_repository.dart';

/// [ScanSharingRepository] over the app's one [Bluey].
class BlueyScanSharingRepository implements ScanSharingRepository {
  BlueyScanSharingRepository(this._bluey);

  final Bluey _bluey;

  @override
  Scanner openScanner() => _bluey.scanner();

  @override
  Future<List<ServerId>> findPeers() async => [
    for (final peer in await _bluey.discoverPeers()) peer.serverId,
  ];
}
