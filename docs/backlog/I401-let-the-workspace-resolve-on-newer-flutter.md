---
id: I401
title: Let the workspace resolve on Flutter newer than 3.47.2
category: bug
severity: low
platform: domain
status: open
last_verified: 2026-11-30
---

## Symptom

`flutter pub get` fails on any Flutter release newer than 3.47.2. Newer Flutter SDKs pin `test_api` 0.7.14 through `flutter_test`, while the guards package's `analyzer ^12.1.0` together with `test ^1.31.0` allows only `test_api` 0.7.11 or 0.7.12, so the workspace has no solution. A contributor on a current Flutter cannot run anything until they install 3.47.2.

## Location

`bluey_guards/pubspec.yaml:11` (`analyzer: ^12.1.0`) and `:13` (`test: ^1.31.0`); the pin in the root `pubspec.yaml` (`flutter: 3.47.2`), which CI's setup action reads through `flutter-version-file`.

## Root cause

The guards (architecture rules, the public API dump, the CI gate tools) read Dart source through `analyzer` 12. The `test` releases that accept that analyzer predate `test_api` 0.7.14.

## Notes

Found when a device check failed to resolve on a newer local Flutter (2026-11-30). Fix sketch: move `bluey_guards` to `analyzer` 13 (and the `test` release that goes with it), adapt the guards to any API changes, then raise the root pin so CI and contributors move together. Until then, use Flutter 3.47.2 (`fvm use 3.47.2`).
