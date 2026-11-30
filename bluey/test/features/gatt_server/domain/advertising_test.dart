import 'package:bluey/src/features/gatt_server/domain/advertise_mode.dart';
import 'package:bluey/src/features/gatt_server/domain/advertised_content.dart';
import 'package:bluey/src/features/gatt_server/domain/advertising.dart';
import 'package:bluey/src/features/gatt_server/domain/advertising_ask.dart';
import 'package:bluey/src/features/gatt_server/domain/advertising_duty.dart';
import 'package:bluey/src/features/gatt_server/domain/advertising_event.dart';
import 'package:bluey/src/features/gatt_server/domain/advertising_failure.dart';
import 'package:bluey/src/features/gatt_server/domain/advertising_input.dart';
import 'package:bluey/src/features/gatt_server/domain/advertising_phase.dart';
import 'package:bluey/src/shared/domain/radio_outage.dart';
import 'package:flutter_test/flutter_test.dart';

final at = DateTime.utc(2026, 11, 30, 9);
const limit = Duration(seconds: 30);
const refusal = AdvertisingRefused(AdvertisingRefusalReason.dataTooLarge);
const outage = RadioOutage.off;

final a = AdvertisingAsk(content: AdvertisedContent(name: 'a'));
final aLimited = AdvertisingAsk(
  content: AdvertisedContent(name: 'a'),
  timeLimit: limit,
);
final b = AdvertisingAsk(
  content: AdvertisedContent(name: 'b'),
  mode: AdvertiseMode.lowLatency,
);

Advertising after(List<AdvertisingInput> inputs) => inputs.fold(
  const Advertising.idle(),
  (advertising, input) => advertising.on(input, at: at).advertising,
);

List<AdvertisingInput> starting() => [StartAsked(a)];
List<AdvertisingInput> on() => [...starting(), const RadioStarted()];
List<AdvertisingInput> stoppingOnRequest() => [...on(), const StopAsked()];
List<AdvertisingInput> stoppingByTimeLimit() => [
  ...on(),
  const TimeLimitReached(),
];
List<AdvertisingInput> replacing() => [...on(), StartAsked(b)];

/// Every phase, each reached through the inputs that lead to it.
final phases = <(String, List<AdvertisingInput> Function())>[
  ('AdvertisingIdle', () => []),
  ('AdvertisingStarting', starting),
  ('AdvertisingOn', on),
  ('AdvertisingStopping by request', stoppingOnRequest),
  ('AdvertisingStopping by its time limit', stoppingByTimeLimit),
  ('AdvertisingReplacing', replacing),
];

void expectStep(
  AdvertisingStep step, {
  required AdvertisingPhase phase,
  AdvertisingDuty? duty,
  List<AdvertisingEvent> events = const [],
  TimeLimit? timeLimit,
  AskOutcome? outcome,
}) {
  expect(step.advertising.phase, phase, reason: 'phase');
  expect(step.duty, duty, reason: 'duty');
  expect(step.events, events, reason: 'events');
  expect(step.timeLimit, timeLimit, reason: 'time limit');
  expect(step.outcome, outcome, reason: 'outcome');
}

/// Runs [input] in every phase named in [cells], expecting what each says,
/// and in every other phase a programming error.
void table(
  String inputName,
  AdvertisingInput Function() input,
  Map<String, void Function(AdvertisingStep step)> cells,
) {
  group(inputName, () {
    for (final (name, inputs) in phases) {
      final cell = cells[name];
      if (cell == null) {
        test('in $name is a programming error', () {
          // arrange
          final advertising = after(inputs());

          // act
          void step() => advertising.on(input(), at: at);

          // assert
          expect(step, throwsStateError);
        });
      } else {
        test('in $name', () {
          // arrange
          final advertising = after(inputs());

          // act
          final step = advertising.on(input(), at: at);

          // assert
          cell(step);
        });
      }
    }
  });
}

void main() {
  group('Advertising', () {
    test('starts idle', () {
      // arrange
      const advertising = Advertising.idle();

      // act
      final phase = advertising.phase;

      // assert
      expect(phase, const AdvertisingIdle());
    });

    test('is left as it was by a step', () {
      // arrange
      final advertising = after(on());

      // act
      advertising.on(const StopAsked(), at: at);

      // assert
      expect(advertising.phase, AdvertisingOn(a));
    });
  });

  group('the values a step answers', () {
    test('are equal by value', () {
      // arrange
      final start = StartAdvertising(a);

      // act
      final same = StartAdvertising(a);

      // assert
      expect(start, same);
      expect(start.hashCode, same.hashCode);
      expect(start, isNot(StartAdvertising(b)));
      expect(const StopAdvertising(), const StopAdvertising());
      expect(
        const StopAdvertising().hashCode,
        const StopAdvertising().hashCode,
      );
      expect(const KeepFor(limit), const KeepFor(limit));
      expect(const KeepFor(limit).hashCode, const KeepFor(limit).hashCode);
      expect(const KeepFor(limit), isNot(const KeepFor(Duration(seconds: 1))));
      expect(const KeepUnlimited(), const KeepUnlimited());
      expect(const KeepUnlimited().hashCode, const KeepUnlimited().hashCode);
      expect(const AskMet(), const AskMet());
      expect(const AskMet().hashCode, const AskMet().hashCode);
      expect(const AskFailed(refusal), const AskFailed(refusal));
      expect(
        const AskFailed(refusal).hashCode,
        const AskFailed(refusal).hashCode,
      );
      expect(
        const AskFailed(refusal),
        isNot(const AskFailed(AdvertisingRadioUnavailable())),
      );
    });

    test('hold their events unmodifiable', () {
      // arrange
      final step = const Advertising.idle().on(StartAsked(a), at: at);

      // act
      void add() => step.events.add(AdvertisingBeganStopping(at));

      // assert
      expect(add, throwsUnsupportedError);
    });
  });

  table('StartAsked', () => StartAsked(b), {
    'AdvertisingIdle':
        (step) => expectStep(
          step,
          phase: AdvertisingStarting(b),
          duty: StartAdvertising(b),
          events: [AdvertisingBeganStarting(at)],
        ),
    'AdvertisingOn':
        (step) => expectStep(
          step,
          phase: AdvertisingReplacing(a, b),
          duty: const StopAdvertising(),
          events: [AdvertisingBeganStopping(at)],
        ),
  });

  group('StartAsked for what is already advertised', () {
    test('in AdvertisingOn keeps the radio and starts the new limit', () {
      // arrange
      final advertising = after(on());

      // act
      final step = advertising.on(StartAsked(aLimited), at: at);

      // assert
      expectStep(
        step,
        phase: AdvertisingOn(aLimited),
        timeLimit: const KeepFor(limit),
        outcome: const AskMet(),
      );
    });

    test('in AdvertisingOn with no limit ends the old one', () {
      // arrange
      final advertising = after([StartAsked(aLimited), const RadioStarted()]);

      // act
      final step = advertising.on(StartAsked(a), at: at);

      // assert
      expectStep(
        step,
        phase: AdvertisingOn(a),
        timeLimit: const KeepUnlimited(),
        outcome: const AskMet(),
      );
    });
  });

  table('StopAsked', () => const StopAsked(), {
    'AdvertisingIdle':
        (step) => expectStep(
          step,
          phase: const AdvertisingIdle(),
          outcome: const AskMet(),
        ),
    'AdvertisingOn':
        (step) => expectStep(
          step,
          phase: AdvertisingStopping(a, StopCause.request),
          duty: const StopAdvertising(),
          events: [AdvertisingBeganStopping(at)],
        ),
  });

  table('TimeLimitReached', () => const TimeLimitReached(), {
    'AdvertisingIdle':
        (step) => expectStep(step, phase: const AdvertisingIdle()),
    'AdvertisingStarting':
        (step) => expectStep(step, phase: AdvertisingStarting(a)),
    'AdvertisingOn':
        (step) => expectStep(
          step,
          phase: AdvertisingStopping(a, StopCause.timeLimit),
          duty: const StopAdvertising(),
          events: [AdvertisingBeganStopping(at)],
        ),
    'AdvertisingStopping by request':
        (step) =>
            expectStep(step, phase: AdvertisingStopping(a, StopCause.request)),
    'AdvertisingStopping by its time limit':
        (step) => expectStep(
          step,
          phase: AdvertisingStopping(a, StopCause.timeLimit),
        ),
    'AdvertisingReplacing':
        (step) => expectStep(step, phase: AdvertisingReplacing(a, b)),
  });

  table('RadioStarted', () => const RadioStarted(), {
    'AdvertisingStarting':
        (step) => expectStep(
          step,
          phase: AdvertisingOn(a),
          events: [AdvertisingStarted(a.content, at)],
          timeLimit: const KeepUnlimited(),
          outcome: const AskMet(),
        ),
  });

  group('RadioStarted for an ask with a time limit', () {
    test('in AdvertisingStarting starts the limit', () {
      // arrange
      final advertising = after([StartAsked(aLimited)]);

      // act
      final step = advertising.on(const RadioStarted(), at: at);

      // assert
      expectStep(
        step,
        phase: AdvertisingOn(aLimited),
        events: [AdvertisingStarted(aLimited.content, at)],
        timeLimit: const KeepFor(limit),
        outcome: const AskMet(),
      );
    });
  });

  table('RadioStartFailed', () => const RadioStartFailed(refusal), {
    'AdvertisingStarting':
        (step) => expectStep(
          step,
          phase: const AdvertisingIdle(),
          events: [AdvertisingStopped(const EndedByFailure(refusal), at)],
          timeLimit: const KeepUnlimited(),
          outcome: const AskFailed(refusal),
        ),
  });

  table('RadioStopped', () => const RadioStopped(), {
    'AdvertisingStopping by request':
        (step) => expectStep(
          step,
          phase: const AdvertisingIdle(),
          events: [AdvertisingStopped(const EndedOnRequest(), at)],
          timeLimit: const KeepUnlimited(),
          outcome: const AskMet(),
        ),
    'AdvertisingStopping by its time limit':
        (step) => expectStep(
          step,
          phase: const AdvertisingIdle(),
          events: [AdvertisingStopped(const EndedByTimeout(), at)],
          timeLimit: const KeepUnlimited(),
        ),
    'AdvertisingReplacing':
        (step) => expectStep(
          step,
          phase: AdvertisingStarting(b),
          duty: StartAdvertising(b),
          events: [
            AdvertisingStopped(const EndedOnRequest(), at),
            AdvertisingBeganStarting(at),
          ],
          timeLimit: const KeepUnlimited(),
        ),
  });

  table('RadioStopFailed', () => const RadioStopFailed(refusal), {
    'AdvertisingStopping by request':
        (step) => expectStep(
          step,
          phase: AdvertisingOn(a),
          events: [AdvertisingStarted(a.content, at)],
          outcome: const AskFailed(refusal),
        ),
    'AdvertisingStopping by its time limit':
        (step) => expectStep(
          step,
          phase: AdvertisingOn(a),
          events: [AdvertisingStarted(a.content, at)],
          timeLimit: const KeepUnlimited(),
        ),
    'AdvertisingReplacing':
        (step) => expectStep(
          step,
          phase: AdvertisingOn(a),
          events: [AdvertisingStarted(a.content, at)],
          outcome: const AskFailed(refusal),
        ),
  });

  final lost = AdvertisingStopped(const EndedByRadioOutage(outage), at);
  const unavailable = AskFailed(AdvertisingRadioUnavailable());
  table('RadioWentAway', () => const RadioWentAway(outage), {
    'AdvertisingIdle':
        (step) => expectStep(step, phase: const AdvertisingIdle()),
    'AdvertisingStarting':
        (step) => expectStep(
          step,
          phase: const AdvertisingIdle(),
          events: [lost],
          timeLimit: const KeepUnlimited(),
          outcome: unavailable,
        ),
    'AdvertisingOn':
        (step) => expectStep(
          step,
          phase: const AdvertisingIdle(),
          events: [lost],
          timeLimit: const KeepUnlimited(),
        ),
    'AdvertisingStopping by request':
        (step) => expectStep(
          step,
          phase: const AdvertisingIdle(),
          events: [lost],
          timeLimit: const KeepUnlimited(),
          outcome: unavailable,
        ),
    'AdvertisingStopping by its time limit':
        (step) => expectStep(
          step,
          phase: const AdvertisingIdle(),
          events: [lost],
          timeLimit: const KeepUnlimited(),
        ),
    'AdvertisingReplacing':
        (step) => expectStep(
          step,
          phase: const AdvertisingIdle(),
          events: [lost],
          timeLimit: const KeepUnlimited(),
          outcome: unavailable,
        ),
  });

  group('after an outage', () {
    test('a later ask advertises again', () {
      // arrange
      final advertising = after([...on(), const RadioWentAway(outage)]);

      // act
      final step = advertising.on(StartAsked(b), at: at);

      // assert
      expectStep(
        step,
        phase: AdvertisingStarting(b),
        duty: StartAdvertising(b),
        events: [AdvertisingBeganStarting(at)],
      );
    });
  });
}
