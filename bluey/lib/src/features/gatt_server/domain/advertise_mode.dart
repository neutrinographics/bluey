/// Advertising mode (Android only).
///
/// Controls the advertising interval and power consumption. Honored only on
/// Android — iOS manages advertising intervals automatically and ignores
/// this value.
enum AdvertiseMode {
  /// Lowest power consumption, ~1000 ms advertising interval. Best for
  /// background advertising where quick discovery isn't critical.
  lowPower,

  /// Balanced power consumption, ~250 ms advertising interval.
  balanced,

  /// Lowest latency, ~100 ms advertising interval. Fastest discovery, highest
  /// power consumption.
  lowLatency,
}
