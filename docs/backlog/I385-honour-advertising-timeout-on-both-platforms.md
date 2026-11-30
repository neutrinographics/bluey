---
id: I385
title: Honour the advertising timeout on both platforms
category: bug
severity: medium
platform: both
status: open
last_verified: 2026-11-30
related: [I081, I051]
---

## Symptom

The advertising `timeout` is ignored on iOS. On Android the radio stops at the timeout but `isAdvertising` stays true natively and in the domain, so the next `startAdvertising` returns success without advertising. A timeout under 1 s becomes no timeout.

## Location

`bluey_ios/ios/Classes/PeripheralManagerImpl.swift:187-219`; `bluey_android/android/src/main/kotlin/com/neutrinographics/bluey/Advertiser.kt:47-50`, `:78-82`.

## Root cause

Found by reading, not run. The timeout is applied in the Android advertiser without telling the layers above it that advertising ended, and iOS has no timeout at all.

## Notes

Found by finding M8 of the [2026-11-17 audit](../reviews/2026-11-17-correctness-and-test-rig-audit.md).

Related to [I081](I081-advertiser-concurrent-start.md) and [I051](I051-advertising-options-not-exposed.md). The Dart half closes in slice 2 (the advertising session learns that advertising ended) and the native half in slice 4. No known-defect test yet: it gets one as the red step of its slice.

## Dart half fixed

Slice 2, advertising pull request ([design](../superpowers/specs/2026-11-27-scanning-and-advertising-sessions-design.md)). The advertising session holds the timeout on its own timer, so it ends advertising to the millisecond on both platforms, a timeout under one second included, and the state and events follow it: `stopping`, then `idle`, with `AdvertisingStoppingEvent` and `AdvertisingStoppedEvent` (`5e57635`, `203732a`). `PlatformAdvertiser` hands the platform `timeoutMs: null` always (`de0fd96`), so Android's native timer never runs and its `isAdvertising` no longer drifts from the radio. A zero or negative timeout means no limit, as the platform read it (`c66bb16`).

Still open, for slice 4 (native completions): the native half. `PlatformAdvertiseConfig.timeoutMs` and Android's native timer in `Advertiser.kt` are unused and go, and iOS needs nothing more, since it never had a timeout. Until then the parameter is dead weight, not a defect an app can meet through Bluey.
