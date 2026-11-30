import 'package:bluey/bluey.dart';

/// What the scan sharing check needs of Bluey: scanners of its own, beside
/// the Devices tab's, and a search for peers, so a person can watch them share
/// one radio scan on a phone.
abstract class ScanSharingRepository {
  /// A new scanner, independent of every other; the caller disposes it.
  Scanner openScanner();

  /// The Bluey peers nearby, found while any other scan keeps running.
  Future<List<ServerId>> findPeers();
}

/// The service every Bluey server advertises, so a scan filtered to it finds
/// the other phone when its Server tab is advertising.
final blueyControlService = UUID('b1e70001-0000-1000-8000-00805f9b34fb');
