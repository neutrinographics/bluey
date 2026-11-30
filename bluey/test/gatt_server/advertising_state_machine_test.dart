import 'dart:async';

import 'package:bluey/bluey.dart';
import 'package:bluey_platform_interface/bluey_platform_interface.dart'
    as platform;
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bluey/src/api/gatt_server/advertising_assembly.dart';
import 'package:bluey/src/features/gatt_server/infrastructure/adapters/platform_advertiser.dart';
import 'package:bluey/src/gatt_server/bluey_server.dart';
import 'package:bluey/src/shared/infrastructure/bluey_event_bus.dart';
import 'package:bluey/src/shared/infrastructure/bluey_logger.dart';

import '../fakes/fake_platform.dart';

/// Counts what the radio is asked, so a test can show that a start which
/// changes nothing reaches no radio.
final class _CountingPlatform extends FakeBlueyPlatform {
  _CountingPlatform() : super(capabilities: platform.Capabilities.android);

  int startsAsked = 0;
  int stopsAsked = 0;

  @override
  Future<void> startAdvertising(platform.PlatformAdvertiseConfig config) {
    startsAsked++;
    return super.startAdvertising(config);
  }

  @override
  Future<void> stopAdvertising() {
    stopsAsked++;
    return super.stopAdvertising();
  }
}

void main() {
  late _CountingPlatform fakePlatform;
  late Bluey bluey;

  setUp(() async {
    fakePlatform = _CountingPlatform();
    platform.BlueyPlatform.instance = fakePlatform;
    fakePlatform.setState(platform.BluetoothState.on);
    bluey = await Bluey.create();
  });

  tearDown(() async {
    await bluey.dispose();
    await fakePlatform.dispose();
  });

  group('Server advertising state machine', () {
    test('initial state is idle', () {
      final server = bluey.server()!;
      expect(server.advertisingState, equals(AdvertisingState.idle));
    });

    test('startAdvertising / stopAdvertising drive transitions', () async {
      final server = bluey.server()!;
      final observed = <AdvertisingState>[];
      final sub = server.advertisingStateChanges.listen(observed.add);

      await server.startAdvertising();
      await pumpEventQueue();
      await server.stopAdvertising();
      await pumpEventQueue();

      expect(
        observed,
        containsAllInOrder([
          AdvertisingState.idle, // replay
          AdvertisingState.starting,
          AdvertisingState.advertising,
          AdvertisingState.stopping,
          AdvertisingState.idle,
        ]),
      );

      await sub.cancel();
    });

    test('isAdvertising derived from state', () async {
      final server = bluey.server()!;
      expect(server.isAdvertising, isFalse);

      await server.startAdvertising();
      expect(server.isAdvertising, isTrue);
      expect(server.advertisingState, equals(AdvertisingState.advertising));

      await server.stopAdvertising();
      expect(server.isAdvertising, isFalse);
    });

    test('transitions to invalidated on adapter off', () async {
      final server = bluey.server()!;
      await server.startAdvertising();
      final observed = <AdvertisingState>[];
      final closed = Completer<void>();
      server.advertisingStateChanges.listen(
        observed.add,
        onDone: closed.complete,
      );

      fakePlatform.setState(platform.BluetoothState.off);
      await closed.future;

      expect(observed.last, equals(AdvertisingState.invalidated));
      expect(server.advertisingState, equals(AdvertisingState.invalidated));
    });

    test('emits AdvertisingStarting/AdvertisingStopping events', () async {
      final server = bluey.server()!;
      final events = <BlueyEvent>[];
      bluey.events.listen(events.add);

      await server.startAdvertising();
      await pumpEventQueue();
      await server.stopAdvertising();
      await pumpEventQueue();

      expect(events.whereType<AdvertisingStartingEvent>().length, equals(1));
      expect(events.whereType<AdvertisingStartedEvent>().length, equals(1));
      expect(events.whereType<AdvertisingStoppingEvent>().length, equals(1));
      expect(events.whereType<AdvertisingStoppedEvent>().length, equals(1));
    });

    // H2 — late subscriber after invalidation observes the terminal
    // `AdvertisingState.invalidated` value followed by onDone. Without
    // this guard, a refactor of `_invalidate`'s ordering or of the
    // `advertisingStateChanges` factory could silently regress late-
    // subscriber semantics (Convention 3).
    test(
      'late subscriber after invalidation receives AdvertisingState.invalidated and onDone',
      () async {
        final server = bluey.server()!;
        fakePlatform.setState(platform.BluetoothState.off);
        await pumpEventQueue();

        final received = <AdvertisingState>[];
        final completer = Completer<void>();
        server.advertisingStateChanges.listen(
          received.add,
          onDone: completer.complete,
        );
        await completer.future;

        expect(received, equals([AdvertisingState.invalidated]));
      },
    );

    // M3 — Stream.multi runs its factory per subscriber so every late
    // subscriber gets the replay. A regression to
    // `StreamController.broadcast(onListen:)` would only fire the
    // replay on the 0→1 transition.
    test('multiple sequential subscribers each receive replay', () async {
      final server = bluey.server()!;

      final firstReplay = await server.advertisingStateChanges.first;
      expect(firstReplay, equals(AdvertisingState.idle));

      final secondReplay = await server.advertisingStateChanges.first;
      expect(secondReplay, equals(AdvertisingState.idle));
    });

    // L1 — same-state writes to _setAdvertisingState must not emit
    // duplicate events on the stream or event bus.
    test('same-state transitions are idempotent', () async {
      final server = bluey.server()!;
      final observed = <AdvertisingState>[];
      final sub = server.advertisingStateChanges.listen(observed.add);

      // Two stopAdvertising calls back-to-back; both short-circuit
      // because we're not currently advertising. No duplicate idle
      // events beyond the single replay value.
      await server.stopAdvertising();
      await server.stopAdvertising();
      await pumpEventQueue();

      expect(observed, equals([AdvertisingState.idle]));

      await sub.cancel();
    });

    // M2 — when the platform rejects startAdvertising, the state
    // machine must roll back to `idle`. The emitted events on
    // `bluey.events` should be Starting → Stopped with no intervening
    // Started; the failure must surface to the caller as a BlueyException.
    test('rolls back to idle when platform start fails', () async {
      final server = bluey.server()!;
      final events = <BlueyEvent>[];
      bluey.events.listen(events.add);

      fakePlatform.advertisingShouldFail = true;
      await expectLater(
        server.startAdvertising(name: 'Boom'),
        throwsA(isA<BlueyPlatformException>()),
      );
      await pumpEventQueue();

      expect(server.advertisingState, equals(AdvertisingState.idle));
      expect(events.whereType<AdvertisingStartingEvent>().length, equals(1));
      expect(events.whereType<AdvertisingStartedEvent>().length, equals(0));
      expect(events.whereType<AdvertisingStoppedEvent>().length, equals(1));
    });

    // Regression guard (PR #32 Codex P2): AdvertisingStartedEvent must
    // carry the `name` and `services` arguments passed to
    // startAdvertising. Without this, consumers of `bluey.events` lose
    // audit information about which name / service UUIDs were
    // advertised.
    test('AdvertisingStartedEvent carries name and services', () async {
      final server = bluey.server()!;
      final events = <BlueyEvent>[];
      bluey.events.listen(events.add);

      final services = [UUID.short(0x180F)];
      await server.startAdvertising(name: 'My Device', services: services);
      await pumpEventQueue();

      final started = events.whereType<AdvertisingStartedEvent>().single;
      expect(started.name, equals('My Device'));
      expect(started.services, equals(services));
    });
  });

  group('One advertising per Bluey', () {
    test('a rejected re-start does not make stopAdvertising a no-op', () async {
      // arrange
      final server = bluey.server()!;
      await server.startAdvertising(name: 'a');
      expect(fakePlatform.isAdvertising, isTrue);
      fakePlatform.advertisingShouldFail = true;

      // act
      await expectLater(server.startAdvertising(name: 'b'), throwsA(anything));
      await server.stopAdvertising();

      // assert
      expect(
        fakePlatform.isAdvertising,
        isFalse,
        reason: 'radio still advertising and can no longer be stopped',
      );
    });

    test(
      'a second start with other content replaces what is advertised',
      () async {
        // arrange
        final server = bluey.server()!;
        await server.startAdvertising(name: 'a');
        final observed = <AdvertisingState>[];
        final sub = server.advertisingStateChanges.listen(observed.add);
        final events = <BlueyEvent>[];
        bluey.events.listen(events.add);
        await pumpEventQueue();

        // act
        await server.startAdvertising(name: 'b');
        await pumpEventQueue();

        // assert
        expect(fakePlatform.advertiseConfig?.name, 'b');
        expect(observed, [
          AdvertisingState.advertising,
          AdvertisingState.stopping,
          AdvertisingState.starting,
          AdvertisingState.advertising,
        ]);
        expect(events.map((e) => e.runtimeType), [
          AdvertisingStoppingEvent,
          AdvertisingStoppedEvent,
          AdvertisingStartingEvent,
          AdvertisingStartedEvent,
        ]);
        await sub.cancel();
      },
    );

    test('the same content again asks the radio nothing', () async {
      // arrange
      final server = bluey.server()!;
      await server.startAdvertising(name: 'a');

      // act
      await server.startAdvertising(name: 'a');

      // assert
      expect(fakePlatform.startsAsked, 1);
      expect(fakePlatform.stopsAsked, 0);
      expect(server.advertisingState, AdvertisingState.advertising);
    });

    test(
      'a refused start throws the edge\'s exception and leaves idle',
      () async {
        // arrange
        final server = bluey.server()!;
        fakePlatform.enqueueFault(
          FakeOp.startAdvertising,
          const platform.PlatformAdvertiseDataTooLargeException('31 bytes'),
        );

        // act
        final started = server.startAdvertising(name: 'far too long a name');

        // assert
        await expectLater(
          started,
          throwsA(
            isA<AdvertisingException>().having(
              (e) => e.reason,
              'reason',
              AdvertisingFailureReason.dataTooBig,
            ),
          ),
        );
        expect(server.advertisingState, AdvertisingState.idle);
      },
    );

    test('a failed stop throws and leaves the state advertising', () async {
      // arrange
      final server = bluey.server()!;
      await server.startAdvertising(name: 'a');
      fakePlatform.enqueueFault(
        FakeOp.stopAdvertising,
        StateError('fake: stop refused'),
      );

      // act
      final stopped = server.stopAdvertising();

      // assert
      await expectLater(stopped, throwsA(isA<BlueyPlatformException>()));
      expect(server.advertisingState, AdvertisingState.advertising);
      expect(fakePlatform.isAdvertising, isTrue);
    });

    test('a timeout ends advertising on the dot and the platform is handed '
        'none', () {
      fakeAsync((async) {
        // arrange
        final server = bluey.server()!;
        final events = <BlueyEvent>[];
        bluey.events.listen(events.add);
        server.startAdvertising(timeout: const Duration(seconds: 5));
        async.flushMicrotasks();
        events.clear();

        // act
        async.elapse(const Duration(milliseconds: 4999));
        final before = server.advertisingState;
        async.elapse(const Duration(milliseconds: 1));

        // assert
        expect(fakePlatform.startsAsked, 1);
        expect(before, AdvertisingState.advertising);
        expect(server.advertisingState, AdvertisingState.idle);
        expect(fakePlatform.isAdvertising, isFalse);
        expect(events.map((e) => e.runtimeType), [
          AdvertisingStoppingEvent,
          AdvertisingStoppedEvent,
        ]);
      });
    });

    test('a timeout is never handed to the platform', () async {
      // arrange
      final server = bluey.server()!;

      // act
      await server.startAdvertising(timeout: const Duration(seconds: 5));

      // assert
      expect(fakePlatform.advertiseConfig?.timeoutMs, isNull);
    });

    test('two servers of one Bluey read the same state, and the second\'s '
        'start replaces the first\'s content', () async {
      // arrange
      final first = bluey.server()!;
      final second = bluey.server()!;
      await first.startAdvertising(name: 'first');

      // act
      final sharedBefore = second.advertisingState;
      await second.startAdvertising(name: 'second');

      // assert
      expect(sharedBefore, AdvertisingState.advertising);
      expect(first.advertisingState, AdvertisingState.advertising);
      expect(fakePlatform.advertiseConfig?.name, 'second');
    });

    test('a server disposed while its start waits on the control service '
        'never starts the radio', () async {
      // arrange
      fakePlatform.holdNextAddService();
      final server = bluey.server()!;
      final started = server.startAdvertising(name: 'a');
      await pumpEventQueue();

      // act
      await server.dispose();
      fakePlatform.resolveHeldAddService();

      // assert
      await expectLater(started, throwsA(isA<StaleHandleException>()));
      expect(fakePlatform.startsAsked, 0);
      expect(fakePlatform.isAdvertising, isFalse);
    });

    test('a server whose Bluey is disposed while its start waits on the '
        'control service never starts the radio', () async {
      // arrange
      fakePlatform.holdNextAddService();
      final server = bluey.server()!;
      final started = server.startAdvertising(name: 'a');
      await pumpEventQueue();

      // act
      await bluey.dispose();
      fakePlatform.resolveHeldAddService();

      // assert
      await expectLater(started, throwsA(isA<StaleHandleException>()));
      expect(fakePlatform.startsAsked, 0);
      expect(fakePlatform.isAdvertising, isFalse);
    });

    for (final timeout in [Duration.zero, const Duration(seconds: -1)]) {
      test('a timeout of ${timeout.inSeconds} s means no limit', () {
        fakeAsync((async) {
          // arrange
          final server = bluey.server()!;

          // act
          server.startAdvertising(timeout: timeout);
          async.flushMicrotasks();
          async.elapse(const Duration(hours: 1));

          // assert
          expect(server.advertisingState, AdvertisingState.advertising);
          expect(fakePlatform.isAdvertising, isTrue);
        });
      });
    }

    test('disposing a server while it advertises stops the radio', () async {
      // arrange
      final server = bluey.server()!;
      await server.startAdvertising(name: 'a');

      // act
      await server.dispose();

      // assert
      expect(fakePlatform.isAdvertising, isFalse);
    });

    test(
      'a disposed Bluey refuses server() with a StateError at once',
      () async {
        // act
        await bluey.dispose();

        // assert
        expect(() => bluey.server(), throwsStateError);
      },
    );

    test('disposing a server an outage invalidated stops the advertising '
        'a later server started, through the shared state', () async {
      // arrange
      final first = bluey.server()!;
      await first.startAdvertising(name: 'first');
      final invalidated = Completer<void>();
      first.advertisingStateChanges.listen(
        (_) {},
        onDone: invalidated.complete,
      );
      fakePlatform.setState(platform.BluetoothState.off);
      await invalidated.future;
      fakePlatform.setState(platform.BluetoothState.on);
      await pumpEventQueue();
      final second = bluey.server()!;
      await second.startAdvertising(name: 'second');

      // act
      await first.dispose();

      // assert
      expect(fakePlatform.isAdvertising, isFalse);
      expect(second.advertisingState, AdvertisingState.idle);
    });

    test('a disposed server tells whoever handed it out, once, so the '
        'Bluey that keeps it can let it go', () async {
      // arrange
      final events = BlueyEventBus();
      final logger = BlueyLogger();
      final assembly = AdvertisingAssembly(
        advertiser: PlatformAdvertiser(fakePlatform),
        publisher: events,
        log: logger,
        now: DateTime.now,
      );
      var told = 0;
      final server = BlueyServer(
        fakePlatform,
        events,
        logger: logger,
        advertising: assembly.session,
        advertisingStateOf: assembly.stateOf,
        advertisingFailureAsException: assembly.failureAsException,
        onDisposed: (_) => told++,
      );

      // act
      await server.dispose();
      await server.dispose();

      // assert
      expect(told, 1);
      await assembly.dispose();
      await events.close();
      await logger.dispose();
    });
  });
}
