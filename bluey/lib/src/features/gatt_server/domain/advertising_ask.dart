import 'package:meta/meta.dart';

import 'advertise_mode.dart';
import 'advertised_content.dart';

/// What a server asks to advertise, how, and for how long.
@immutable
final class AdvertisingAsk {
  const AdvertisingAsk({required this.content, this.mode, this.timeLimit});

  final AdvertisedContent content;

  /// Absent when the app states no preference, so the platform's own
  /// interval stands.
  final AdvertiseMode? mode;

  /// Absent for advertising that runs until it is stopped.
  final Duration? timeLimit;

  /// Same content and mode; the time limit is not part of what is
  /// advertised, so an ask that differs only by it needs no restart.
  bool advertisesTheSameAs(AdvertisingAsk other) =>
      other.content == content && other.mode == mode;

  @override
  bool operator ==(Object other) =>
      other is AdvertisingAsk &&
      advertisesTheSameAs(other) &&
      other.timeLimit == timeLimit;

  @override
  int get hashCode => Object.hash(content, mode, timeLimit);
}
