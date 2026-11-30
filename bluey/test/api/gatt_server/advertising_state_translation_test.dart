import 'package:bluey/src/api/gatt_server/advertising_state_translation.dart';
import 'package:bluey/src/features/gatt_server/domain/advertised_content.dart';
import 'package:bluey/src/features/gatt_server/domain/advertising_ask.dart';
import 'package:bluey/src/features/gatt_server/domain/advertising_phase.dart';
import 'package:bluey/src/gatt_server/advertising_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('advertisingStateOf', () {
    final first = AdvertisingAsk(content: AdvertisedContent(name: 'a'));
    final second = AdvertisingAsk(content: AdvertisedContent(name: 'b'));

    // (name, phase, the state an app reads)
    final rows = <(String, AdvertisingPhase, AdvertisingState)>[
      ('idle', const AdvertisingIdle(), AdvertisingState.idle),
      ('starting', AdvertisingStarting(first), AdvertisingState.starting),
      ('on', AdvertisingOn(first), AdvertisingState.advertising),
      (
        'stopping on request',
        AdvertisingStopping(first, StopCause.request),
        AdvertisingState.stopping,
      ),
      (
        'stopping for its time limit',
        AdvertisingStopping(first, StopCause.timeLimit),
        AdvertisingState.stopping,
      ),
      (
        'replacing',
        AdvertisingReplacing(first, second),
        AdvertisingState.stopping,
      ),
    ];

    for (final (name, phase, state) in rows) {
      test('advertising $name reads as ${state.name}', () {
        // arrange
        final given = phase;

        // act
        final read = advertisingStateOf(given);

        // assert
        expect(read, state);
      });
    }
  });
}
