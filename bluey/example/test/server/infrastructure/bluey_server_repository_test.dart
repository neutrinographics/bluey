import 'package:bluey_example/features/server/infrastructure/bluey_server_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../mocks/mock_bluey.dart';

void main() {
  late MockBluey bluey;
  late MockServer server;

  setUp(() {
    bluey = MockBluey();
    server = MockServer();
    when(() => bluey.server()).thenReturn(server);
    when(
      () => server.startAdvertising(
        name: any(named: 'name'),
        services: any(named: 'services'),
        manufacturerData: any(named: 'manufacturerData'),
        timeout: any(named: 'timeout'),
        peerDiscoverable: any(named: 'peerDiscoverable'),
      ),
    ).thenAnswer((_) async {});
  });

  test('advertising makes the server discoverable as a Bluey peer', () async {
    // act
    await BlueyServerRepository(bluey).startAdvertising(name: 'Bluey');

    // assert
    verify(
      () => server.startAdvertising(
        name: 'Bluey',
        services: null,
        manufacturerData: null,
        timeout: null,
        peerDiscoverable: true,
      ),
    ).called(1);
  });
}
