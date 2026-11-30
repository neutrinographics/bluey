---
id: I386
title: Guard advertising state against a rejected restart
category: bug
severity: low
platform: domain
status: fixed
last_verified: 2026-11-30
fixed_in: 203732a
related: [I385]
---

## Symptom

`startAdvertising` has no state guard. A rejected restart rolls the state back to `idle` while the radio still advertises, and `stopAdvertising()` becomes a no-op. A platform error during stop strands the state in `stopping`.

## Location

`bluey/lib/src/gatt_server/bluey_server.dart:606`, `:709`.

## Root cause

The advertising state is rolled back by hand on each failure path, so a failure that leaves the radio in a different state than the rollback assumes leaves the domain stale.

## Notes

Found by finding L1 of the [2026-11-17 audit](../reviews/2026-11-17-correctness-and-test-rig-audit.md). Closed by slice 2 (scanning and advertising sessions) of the architecture foundation ([design](../superpowers/specs/2026-11-17-architecture-foundation-design.md)).

Closes with the advertising session in slice 2. Test: group `L1 (I386)` in `bluey/test/known_defects/domain_known_defects_test.dart`.

## Fixed

Slice 2, advertising pull request ([design](../superpowers/specs/2026-11-27-scanning-and-advertising-sessions-design.md)). Advertising is one state machine, GATT Server's `Advertising`, shared by every server of a `Bluey` and run by one `AdvertisingSession`, so no failure path rolls a state back by hand. A start while advertising is a replace, stop then start, since Android's native start answers success and does nothing while it already advertises; a refused restart therefore leaves the radio quiet and the state `idle`, and `stopAdvertising()` still works. A failed stop leaves the state `advertising`, the last state the radio confirmed, and throws. The aggregate landed in `c399160`, the session in `5e57635` and `BlueyServer` asks it from `203732a`, where the known-defect test (L1) moved into `bluey/test/gatt_server/advertising_state_machine_test.dart`, group "One advertising per Bluey", and was struck from the roster.
