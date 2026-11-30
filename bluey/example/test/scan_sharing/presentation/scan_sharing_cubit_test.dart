import 'dart:async';

import 'package:bluey/bluey.dart';
import 'package:bluey_example/features/scan_sharing/domain/scan_sharing_repository.dart';
import 'package:bluey_example/features/scan_sharing/presentation/scan_sharing_cubit.dart';
import 'package:bluey_example/features/scan_sharing/presentation/scan_sharing_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockRepository extends Mock implements ScanSharingRepository {}

class _MockScanner extends Mock implements Scanner {}

/// One scanner whose results and states a test puts on by hand.
class _Scanned {
  _Scanned() {
    when(() => scanner.stateChanges).thenAnswer((_) => states.stream);
    when(() => scanner.scan(services: any(named: 'services'))).thenAnswer((_) {
      results = StreamController<ScanResult>(sync: true);
      return results.stream;
    });
  }

  final scanner = _MockScanner();
  final states = StreamController<ScanState>.broadcast(sync: true);

  /// The latest scan's results, since each scan is a stream of its own.
  late StreamController<ScanResult> results;
}

ScanResult _resultFrom(String address) => ScanResult(
  device: Device(address: DeviceAddress(address)),
  rssi: -60,
  advertisement: Advertisement.empty(),
  lastSeen: DateTime.utc(2026, 11, 30),
);

void main() {
  late _MockRepository repository;
  late _Scanned first;
  late _Scanned second;
  late ScanSharingCubit cubit;

  setUp(() {
    repository = _MockRepository();
    first = _Scanned();
    second = _Scanned();
    final scanners = [first.scanner, second.scanner];
    when(
      () => repository.openScanner(),
    ).thenAnswer((_) => scanners.removeAt(0));
    cubit = ScanSharingCubit(repository);
  });

  tearDown(() => cubit.close());

  group('the two lanes', () {
    test('the everything lane asks for every device', () {
      // act
      cubit.start(Lane.everything);

      // assert
      verify(() => first.scanner.scan(services: null)).called(1);
    });

    test('the Bluey lane asks only for the lifecycle control service', () {
      // act
      cubit.start(Lane.blueyServers);

      // assert
      verify(
        () => first.scanner.scan(services: [blueyControlService]),
      ).called(1);
    });

    test('each lane counts only its own results', () {
      // arrange
      cubit.start(Lane.everything);
      cubit.start(Lane.blueyServers);

      // act
      first.results.add(_resultFrom('AA:00:00:00:00:01'));
      first.results.add(_resultFrom('AA:00:00:00:00:02'));
      second.results.add(_resultFrom('AA:00:00:00:00:01'));

      // assert
      expect(cubit.state.lane(Lane.everything).results, 2);
      expect(cubit.state.lane(Lane.everything).devices, hasLength(2));
      expect(cubit.state.lane(Lane.blueyServers).results, 1);
    });

    test('stopping one lane leaves the other receiving', () async {
      // arrange
      cubit.start(Lane.everything);
      cubit.start(Lane.blueyServers);

      // act
      await cubit.stop(Lane.everything);
      second.results.add(_resultFrom('AA:00:00:00:00:01'));

      // assert
      expect(first.results.hasListener, isFalse);
      expect(cubit.state.lane(Lane.blueyServers).results, 1);
    });

    test("a lane shows its scanner's state", () {
      // arrange
      cubit.start(Lane.everything);

      // act
      first.states.add(ScanState.scanning);

      // assert
      expect(cubit.state.lane(Lane.everything).scanState, ScanState.scanning);
      expect(cubit.state.lane(Lane.blueyServers).scanState, ScanState.stopped);
    });

    test('a refused scan shows on its lane alone', () {
      // arrange
      cubit.start(Lane.everything);
      cubit.start(Lane.blueyServers);

      // act
      first.results.addError(StateError('refused'));

      // assert
      expect(cubit.state.lane(Lane.everything).error, contains('refused'));
      expect(cubit.state.lane(Lane.blueyServers).error, isNull);
    });

    test('starting a lane again starts its count afresh', () async {
      // arrange
      cubit.start(Lane.everything);
      first.results.add(_resultFrom('AA:00:00:00:00:01'));
      await cubit.stop(Lane.everything);

      // act
      cubit.start(Lane.everything);

      // assert
      expect(cubit.state.lane(Lane.everything).results, 0);
      verify(() => repository.openScanner()).called(1);
    });
  });

  group('finding peers', () {
    test('shows the peers found', () async {
      // arrange
      final peer = ServerId('b1e70001-0000-1000-8000-00805f9b34fb');
      when(() => repository.findPeers()).thenAnswer((_) async => [peer]);

      // act
      final searching = cubit.findPeers();
      expect(cubit.state.peers, isA<Searching>());
      await searching;

      // assert
      expect((cubit.state.peers as PeersFound).peers, [peer]);
    });

    test('shows why a search failed', () async {
      // arrange
      when(() => repository.findPeers()).thenThrow(StateError('refused'));

      // act
      await cubit.findPeers();

      // assert
      expect((cubit.state.peers as SearchFailed).message, contains('refused'));
    });
  });

  test('closing disposes every scanner it opened', () async {
    // arrange
    cubit.start(Lane.everything);
    cubit.start(Lane.blueyServers);

    // act
    await cubit.close();

    // assert
    verify(() => first.scanner.dispose()).called(1);
    verify(() => second.scanner.dispose()).called(1);
  });
}
