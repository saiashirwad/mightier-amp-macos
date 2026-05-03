# Mightier Amp macOS v1 Work Plan

## TL;DR

> **Summary**: Build a native macOS Swift app from the blank `mighty.app` repo that controls a NUX Mighty Air over Bluetooth LE MIDI, using a testable Swift package core plus an Xcode SwiftUI app target. The plan intentionally implements the Flutter-compatible 7-slot Mighty Air chain for v1, not the broader 9-slot chain listed in the PRD.
> **Deliverables**:
>
> - Swift package modules: `MightierCore`, `MightierBLE`, `MightierStorage`, `MightierQR`
> - Xcode macOS SwiftUI app target: `MightierAmp`
> - BLE scan/connect/disconnect, MIDI queue, device detection, preset protocol, editor UI, local storage, import/export, QR sharing, menu/status/accessibility polish
> - Automated unit/UI tests, Flutter compatibility fixtures, and environment-gated Mighty Air hardware QA checklist
>   **Effort**: Large
>   **Parallel**: YES - 4 implementation waves + final verification wave
>   **Critical Path**: Task 1 → Task 2 → Tasks 3-6 → Tasks 7-11 → Task 12 → Final Verification

## Context

### Original Request

- User requested: `create a plan based on @AGENTS.md`.
- Source PRD: `/Users/texoport/code/mighty.app/AGENTS.md`.
- Current repo state: blank except `AGENTS.md`; no `Package.swift`, no Xcode project, no source, no tests, not a git repo.

### Interview Summary

- No interview questions were needed because the user explicitly requested plan generation from the PRD and research resolved the critical technical defaults.
- Defaults applied:
  - App name: `Mightier Amp`
  - Bundle identifier placeholder: `app.mighty.MightierAmp`
  - Minimum macOS: 13 Ventura
  - UI: SwiftUI + MVVM, with AppKit adapters only if required for status item/file panels
  - BLE: direct CoreBluetooth, no CoreMIDI endpoint for v1
  - Dependencies: Apple frameworks only; no third-party runtime dependencies
  - Distribution: development/direct build only; Mac App Store/notarization/release signing out of scope
  - Sandboxing: enabled with Bluetooth, camera, and user-selected file read/write entitlements

### Metis Review (gaps addressed)

- Resolved SwiftPM/Xcode tension: core logic lives in Swift package modules for `swift build`/`swift test`; app bundle, entitlements, Info.plist, assets, and SwiftUI lifecycle live in `MightierAmp.xcodeproj` and are verified with `xcodebuild`.
- Hardware QA is separated from automated completion: agent completion requires fakes/fixtures/builds; release validation requires real Mighty Air hardware or records `blocked-by-hardware` evidence.
- BLE edge cases, MIDI queue behavior, Flutter compatibility fixtures, storage atomicity, QR edge cases, privacy entitlements, and UI scope limits are explicit task acceptance criteria.
- Scope creep guardrail: implement Mighty Air v1 only; no USB MIDI, CoreMIDI endpoint, multi-amp management, cloud/account/community sharing, DAW integration, or 9-slot generic editor.

## Work Objectives

### Core Objective

Ship a testable native macOS Swift app that discovers, connects to, identifies, and controls a NUX Mighty Air over BLE MIDI, while supporting Flutter-compatible preset storage/import/export/QR sharing.

### Deliverables

- `Package.swift` with library modules and test targets.
- `MightierAmp.xcodeproj` with a macOS app target and scheme named `MightierAmp`.
- `MightierAmp/Resources/Info.plist` containing Bluetooth and camera usage strings.
- `MightierAmp/Resources/MightierAmp.entitlements` with App Sandbox, Bluetooth, camera, and user-selected file read/write entitlements.
- Source modules under `Sources/` and tests under `Tests/`.
- App target files under `MightierAmp/`.
- Compatibility fixtures under `Tests/Fixtures/FlutterCompatibility/`.
- Hardware QA scripts/checklists and evidence under `.sisyphus/evidence/` during execution.

### Definition of Done (verifiable conditions with commands)

- `swift build -Xswiftc -warnings-as-errors` exits `0`.
- `swift test -Xswiftc -warnings-as-errors` exits `0`.
- `xcodebuild -project MightierAmp.xcodeproj -scheme MightierAmp -configuration Debug SWIFT_TREAT_WARNINGS_AS_ERRORS=YES build` exits `0`.
- `xcodebuild -project MightierAmp.xcodeproj -scheme MightierAmp -configuration Debug test` exits `0`.
- `xcodebuild -list -project MightierAmp.xcodeproj` lists target and scheme `MightierAmp`.
- Automated tests cover happy and failure paths for BLE state, scanning, connection discovery, MIDI byte formatting, queue rate limiting, firmware parsing, preset parsing, JSON import/export, QR validation, and storage corruption handling.
- Hardware release validation either passes with a real Mighty Air or records `blocked-by-hardware` with exact commands/steps, logs, and expected observations.

### Must Have

- Mighty Air BLE MIDI service UUID: `03b80e5a-ede8-4b33-a751-6ce34ec4c700`.
- MIDI characteristic UUID: `7772e5db-3868-4112-a1a9-f2669d106bf3`.
- CC message format: `[0x80, 0x80, 0xB0, controlNumber, value]` from Flutter reference. If the PRD's shorthand `[0x80, 0x80, CC, param, value]` is encountered, implement `CC = 0xB0`.
- 10ms minimum delay between outgoing MIDI writes.
- Notifications enabled on the MIDI characteristic before expecting inbound SysEx/preset data.
- 7-slot Mighty Air chain: Gate → EFX → Amp → Cabinet → Modulation → Delay → Reverb.
- Local storage under `~/Library/Application Support/MightierAmp/presets/` or sandbox-container equivalent.
- QR prefix compatibility: `nux://MightyAmp:` with base64 payload.

### Must NOT Have (guardrails, AI slop patterns, scope boundaries)

- Do not implement Compressor/EQ as visible Mighty Air v1 controls; they are future `DeviceProfile` extension points only.
- Do not build generic multi-amp UI beyond `DeviceProfile` protocol + `MightyAirProfile` + graceful unknown-device state.
- Do not expose a CoreMIDI endpoint, USB MIDI path, DAW integration, MIDI controller support, cloud sync, accounts, online sharing, jam tracks, audio playback, iOS, Windows, or Linux.
- Do not put `CBCentralManager`, `CBPeripheral`, or delegates directly inside SwiftUI views.
- Do not add third-party dependencies.
- Do not claim BLE stories complete without hardware evidence or an explicit `blocked-by-hardware` record.
- Do not make UI polish block protocol correctness.
- Do not store presets by unsanitized preset name; use UUID filenames.

## Verification Strategy

> ZERO HUMAN INTERVENTION for automated gates; hardware release validation is environment-gated and must record evidence.

- Test decision: tests-after per task, with TDD-style fixture creation for protocol/preset/QR tasks where practical; framework: XCTest + Xcode UI tests where feasible.
- QA policy: Every task has agent-executed scenarios. Hardware-only behavior records `blocked-by-hardware` if no Mighty Air is present.
- Evidence: `.sisyphus/evidence/task-{N}-{slug}.{ext}`.
- Required command suite after each task that touches buildable code:
  ```bash
  swift build -Xswiftc -warnings-as-errors
  swift test -Xswiftc -warnings-as-errors
  xcodebuild -project MightierAmp.xcodeproj -scheme MightierAmp -configuration Debug SWIFT_TREAT_WARNINGS_AS_ERRORS=YES build
  ```

## Execution Strategy

### Parallel Execution Waves

> Target: 5-8 tasks per wave where possible. Task 1 is a single critical foundation exception because all source/test paths and build commands depend on it.

Wave 1: Task 1 (`deep`) creates buildable Swift package + Xcode app foundation.
Wave 2: Tasks 2-6 (`deep`, `unspecified-high`) build core protocol, BLE, MIDI, device, preset foundations.
Wave 3: Tasks 7-11 (`visual-engineering`, `unspecified-high`, `deep`) build editor UI, storage, import/export, QR, and UI shell flows.
Wave 4: Task 12 (`visual-engineering`) completes macOS polish, menus, status item, accessibility, app icon.
Final Wave: F1-F4 review agents run in parallel.

### Dependency Matrix (full, all tasks)

| Task                              | Blocked By | Blocks             |
| --------------------------------- | ---------- | ------------------ |
| 1 Project foundation              | none       | 2-12               |
| 2 Flutter fixtures + domain model | 1          | 4-11               |
| 3 BLE manager + scan/connect      | 1          | 4,5,8              |
| 4 MIDI communication queue        | 2,3        | 5,6,7              |
| 5 Device detection/profile        | 2,3,4      | 6,7,8              |
| 6 Preset device protocol          | 2,4,5      | 7,9,10,11          |
| 7 Effects/parameter model         | 2,4,5,6    | 8                  |
| 8 SwiftUI connection/editor UI    | 3,5,7      | 12                 |
| 9 Local preset storage            | 2,6        | 10,11,12           |
| 10 Import/export                  | 2,6,9      | 11,12              |
| 11 QR sharing                     | 2,9,10     | 12                 |
| 12 UI polish/layout/accessibility | 8,9,10,11  | Final Verification |

### Agent Dispatch Summary (wave → task count → categories)

- Wave 1 → 1 task → `deep`
- Wave 2 → 5 tasks → `deep`, `unspecified-high`
- Wave 3 → 5 tasks → `visual-engineering`, `unspecified-high`, `deep`
- Wave 4 → 1 task → `visual-engineering`
- Final → 4 review tasks → `oracle`, `unspecified-high`, `deep`

## TODOs

> Implementation + Test = ONE task. Never separate.
> EVERY task MUST have: Agent Profile + Parallelization + QA Scenarios.

- [x] 1. Create Swift package and Xcode macOS app foundation

  **What to do**: Create `Package.swift`, `Sources/MightierCore`, `Sources/MightierBLE`, `Sources/MightierStorage`, `Sources/MightierQR`, corresponding `Tests/*Tests`, and `MightierAmp.xcodeproj` with app target/scheme `MightierAmp`. Add `MightierAmp/MightierAmpApp.swift`, `MightierAmp/App/AppModel.swift`, `MightierAmp/Views/ContentView.swift`, `MightierAmp/Resources/Info.plist`, `MightierAmp/Resources/MightierAmp.entitlements`, and `MightierAmp/Assets.xcassets`. Configure macOS 13 minimum, Swift warnings as errors, App Sandbox, Bluetooth entitlement, camera entitlement, user-selected file read/write entitlement, `NSBluetoothAlwaysUsageDescription`, and `NSCameraUsageDescription`.
  **Must NOT do**: Do not add business logic beyond placeholder app shell and module stubs. Do not add external dependencies. Do not skip app-bundle verification.

  **Recommended Agent Profile**:
  - Category: `deep` - Reason: foundational build system and app bundle setup impacts every later task.
  - Skills: [] - No special skill required.
  - Omitted: [`visual-engineering`] - UI design is not the focus yet.

  **Parallelization**: Can Parallel: NO | Wave 1 | Blocks: 2-12 | Blocked By: none

  **References**:
  - PRD: `AGENTS.md:37-47` - US-001 project setup and CoreBluetooth permission requirements.
  - PRD: `AGENTS.md:217-222` - built-in Apple framework dependency rule.
  - Apple: `https://developer.apple.com/documentation/bundleresources/information_property_list/nsbluetoothalwaysusagedescription` - Bluetooth usage string.
  - Apple: `https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.security.device.bluetooth` - Bluetooth sandbox entitlement.
  - Apple: `https://developer.apple.com/documentation/bundleresources/information_property_list/nscamerausagedescription` - camera usage string for QR scanning.

  **Acceptance Criteria**:
  - [ ] `Package.swift` defines library products/targets for `MightierCore`, `MightierBLE`, `MightierStorage`, `MightierQR`, and test targets for each.
  - [ ] `xcodebuild -list -project MightierAmp.xcodeproj` prints a target and scheme named `MightierAmp`.
  - [ ] `swift build -Xswiftc -warnings-as-errors` exits `0`.
  - [ ] `swift test -Xswiftc -warnings-as-errors` exits `0`.
  - [ ] `xcodebuild -project MightierAmp.xcodeproj -scheme MightierAmp -configuration Debug SWIFT_TREAT_WARNINGS_AS_ERRORS=YES build` exits `0`.
  - [ ] Info.plist contains `NSBluetoothAlwaysUsageDescription` and `NSCameraUsageDescription` with user-facing copy.
  - [ ] Entitlements file enables App Sandbox, Bluetooth, camera, and user-selected read/write file access.

  **QA Scenarios**:

  ```
  Scenario: Foundation builds cleanly
    Tool: Bash
    Steps: Run `swift build -Xswiftc -warnings-as-errors && swift test -Xswiftc -warnings-as-errors && xcodebuild -project MightierAmp.xcodeproj -scheme MightierAmp -configuration Debug SWIFT_TREAT_WARNINGS_AS_ERRORS=YES build`.
    Expected: All commands exit 0; xcodebuild output includes `** BUILD SUCCEEDED **`.
    Evidence: .sisyphus/evidence/task-1-foundation-build.log

  Scenario: Required privacy and sandbox keys exist
    Tool: Bash
    Steps: Run `/usr/libexec/PlistBuddy -c 'Print :NSBluetoothAlwaysUsageDescription' MightierAmp/Resources/Info.plist`, `/usr/libexec/PlistBuddy -c 'Print :NSCameraUsageDescription' MightierAmp/Resources/Info.plist`, and `/usr/libexec/PlistBuddy -c 'Print :com.apple.security.device.bluetooth' MightierAmp/Resources/MightierAmp.entitlements`.
    Expected: Usage strings are non-empty; Bluetooth entitlement prints `true`; no command exits non-zero.
    Evidence: .sisyphus/evidence/task-1-entitlements.log
  ```

  **Commit**: NO | Message: N/A | Files: all foundation files. Reason: current directory is not a git repo; do not initialize git without explicit user request.

- [x] 2. Port Flutter compatibility fixtures and Mighty Air domain model

  **What to do**: Create pure Swift models in `MightierCore`: `DeviceProfile`, `MightyAirProfile`, `EffectSlot`, `EffectDefinition`, `EffectParameter`, `Preset`, `PresetEnvelope`, `FirmwareVersion`, `DeviceIdentity`, and validation errors. Create fixtures under `Tests/Fixtures/FlutterCompatibility/` for BLE UUID constants, CC bytes, SysEx examples, Mighty Air slot IDs, preset JSON single/multiple examples, local storage envelope, and QR prefix/base64 samples derived from `/tmp/mightier_amp`. Encode the 7-slot Mighty Air v1 chain only.
  **Must NOT do**: Do not expose Compressor/EQ in the Mighty Air UI/domain profile. Do not invent unsupported NUX models. Do not preserve Flutter mobile storage path assumptions.

  **Recommended Agent Profile**:
  - Category: `deep` - Reason: compatibility modeling and fixture correctness drive downstream protocol work.
  - Skills: [`tdd`] - Fixture-first domain tests reduce protocol ambiguity.
  - Omitted: [`visual-engineering`] - No UI work.

  **Parallelization**: Can Parallel: YES | Wave 2 | Blocks: 4-11 | Blocked By: 1

  **References**:
  - PRD: `AGENTS.md:185-194` - v1 non-goals and Mighty Air focus.
  - Flutter: `/tmp/mightier_amp/lib/bluetooth/devices/NuxMightyPlugAir.dart` - BLE names, product/vendor IDs, channel count, chain length, QR IDs.
  - Flutter: `/tmp/mightier_amp/lib/bluetooth/devices/NuxFXID.dart` - Plug Air slot IDs.
  - Flutter: `/tmp/mightier_amp/lib/bluetooth/devices/presets/PlugAirPreset.dart` - effect lists and switchability.
  - Flutter: `/tmp/mightier_amp/lib/bluetooth/devices/NuxDevice.dart` - JSON/QR conversion shape.
  - Flutter: `/tmp/mightier_amp/lib/platform/presetsStorage.dart` - storage envelope and export shapes.

  **Acceptance Criteria**:
  - [ ] `MightyAirProfile.effectsChain` returns exactly seven slots in order: Gate, EFX, Amp, Cabinet, Modulation, Delay, Reverb.
  - [ ] Tests assert no Compressor/EQ slots are present for Mighty Air v1.
  - [ ] Tests assert BLE service/characteristic UUID constants match Flutter references.
  - [ ] Tests load and validate fixture JSON for `type: preset-single`, `type: preset-multiple`, and storage envelope `{ "Version": 2, "Categories": [...] }`.
  - [ ] Tests validate QR prefix `nux://MightyAmp:` and Mighty Air QR device IDs `11` and alt `6`.

  **QA Scenarios**:

  ```
  Scenario: Mighty Air model fixtures pass
    Tool: Bash
    Steps: Run `swift test -Xswiftc -warnings-as-errors --filter MightierCoreTests`.
    Expected: Output reports all `MightierCoreTests` passing; no warnings.
    Evidence: .sisyphus/evidence/task-2-core-fixtures.log

  Scenario: 9-slot PRD chain is rejected for Mighty Air v1
    Tool: Bash
    Steps: Run the test named `MightyAirProfileRejectsCompressorAndEQ`.
    Expected: Test passes by asserting only 7 slots and absence of Compressor/EQ.
    Evidence: .sisyphus/evidence/task-2-chain-scope.log
  ```

  **Commit**: NO | Message: N/A | Files: `Sources/MightierCore/**`, `Tests/MightierCoreTests/**`, `Tests/Fixtures/FlutterCompatibility/**`.

- [x] 3. Implement BLE state, scan, connect, discovery, and disconnect handling

  **What to do**: In `MightierBLE`, create app-owned abstractions (`CentralManaging`, `PeripheralRepresenting`, `CharacteristicRepresenting`, `BLEScanning`, `BLEConnectionManaging`) and production CoreBluetooth adapters. Implement `BLEManager` state machine for powered on/off/unauthorized/unsupported/resetting, scan timeout, duplicate advertisement merging, RSSI updates, connection timeout, service discovery, characteristic discovery, notification enablement, graceful disconnect, reconnect readiness, and error propagation. UI-facing state must be plain Swift types, not CoreBluetooth types.
  **Must NOT do**: Do not put CoreBluetooth delegates into SwiftUI views. Do not scan before `.poweredOn`. Do not assume service/characteristic exists.

  **Recommended Agent Profile**:
  - Category: `unspecified-high` - Reason: state machine and fakeable adapters are non-trivial but bounded.
  - Skills: [`tdd`] - BLE edge cases must be test-driven with fakes.
  - Omitted: [`agent-browser`] - No browser automation.

  **Parallelization**: Can Parallel: YES | Wave 2 | Blocks: 4,5,8 | Blocked By: 1

  **References**:
  - PRD: `AGENTS.md:49-59` - scan/connect acceptance criteria.
  - Flutter: `/tmp/mightier_amp/lib/bluetooth/ble_controllers/BLEController.dart` - service/characteristic UUIDs and queued writes.
  - Flutter: `/tmp/mightier_amp/plugins/mighty_ble/android/src/main/java/com/tuntori/mighty_ble/BLEManager.java` - scan/discover/notify/write flow.
  - Apple: `https://developer.apple.com/documentation/corebluetooth/cbcentralmanager` - central manager lifecycle.
  - Apple: `https://developer.apple.com/documentation/corebluetooth/cbperipheraldelegate` - discovery callbacks.

  **Acceptance Criteria**:
  - [ ] Scanning starts only when state is `.poweredOn` and uses MIDI service UUID filter.
  - [ ] Tests cover unsupported, unauthorized, powered off, resetting, powered on, no devices timeout, duplicate advertisements, RSSI update, connection timeout, disconnect during service discovery, missing MIDI service, missing MIDI characteristic, characteristic missing write support, and reconnect after disconnect.
  - [ ] Production adapter enables notifications on the MIDI characteristic after discovery.
  - [ ] `swift test -Xswiftc -warnings-as-errors --filter MightierBLETests` exits `0`.

  **QA Scenarios**:

  ```
  Scenario: Fake peripheral connects and discovers MIDI characteristic
    Tool: Bash
    Steps: Run `swift test -Xswiftc -warnings-as-errors --filter BLEManagerConnectDiscoveryHappyPath`.
    Expected: Test passes; manager state transitions scanning → connecting → discovering → connected; notification enable requested once.
    Evidence: .sisyphus/evidence/task-3-ble-happy.log

  Scenario: Peripheral missing MIDI characteristic fails gracefully
    Tool: Bash
    Steps: Run `swift test -Xswiftc -warnings-as-errors --filter BLEManagerMissingMIDICharacteristic`.
    Expected: Test passes; manager emits recoverable `.missingMIDICharacteristic` error and returns to disconnected/ready state.
    Evidence: .sisyphus/evidence/task-3-ble-error.log
  ```

  **Commit**: NO | Message: N/A | Files: `Sources/MightierBLE/**`, `Tests/MightierBLETests/**`.

- [x] 4. Implement MIDI CC/SysEx communication and rate-limited queue

  **What to do**: In `MightierCore`/`MightierBLE`, implement `MIDIMessage`, `BLEMIDIPacket`, `MIDIManager`, `MIDIWriteQueue`, and injectable clock/sleeper. Encode CC messages as `[0x80, 0x80, 0xB0, controlNumber, value]`. Clamp/reject invalid `0...127` values per explicit API contract: public safe setters clamp UI values; low-level packet constructors reject invalid bytes. Implement SysEx framing compatible with Flutter constants, inbound data parsing hooks, preset chunk assembly entry points, `.withResponse` for critical writes, `.withoutResponse` only when supported for realtime CC, 10ms minimum delay between writes, queue flush/cancel on disconnect, and `maximumWriteValueLength(for:)` validation.
  **Must NOT do**: Do not send every slider tick directly. Do not write without checking characteristic properties. Do not ignore write failures.

  **Recommended Agent Profile**:
  - Category: `deep` - Reason: protocol correctness and queue behavior are central app risks.
  - Skills: [`tdd`] - Golden byte tests required.
  - Omitted: [`visual-engineering`] - No UI work.

  **Parallelization**: Can Parallel: YES | Wave 2 | Blocks: 5,6,7 | Blocked By: 2,3

  **References**:
  - PRD: `AGENTS.md:61-71` - MIDI layer acceptance criteria.
  - PRD: `AGENTS.md:205-215` - BLE MIDI notes and 10ms rate limiting.
  - Flutter: `/tmp/mightier_amp/lib/bluetooth/devices/communication/communication.dart` - `createCCMessage`, SysEx framing.
  - Flutter: `/tmp/mightier_amp/lib/bluetooth/devices/NuxConstants.dart` - message IDs and constants.
  - Apple: `https://developer.apple.com/documentation/corebluetooth/cbperipheral/writevalue(_:for:type:)` - write call.
  - Apple: `https://developer.apple.com/documentation/corebluetooth/cbperipheral/maximumwritevaluelength(for:)` - payload length guard.

  **Acceptance Criteria**:
  - [ ] Golden tests assert `createCCMessage(12, 34)` outputs `[0x80, 0x80, 0xB0, 12, 34]`.
  - [ ] Invalid low-level CC values outside `0...127` throw/return validation errors.
  - [ ] UI-facing value mapper clamps supported slider ranges into MIDI `0...127` with tests.
  - [ ] Queue tests prove at least 10ms between writes using injectable clock.
  - [ ] Queue flushes/cancels on disconnect.
  - [ ] Critical SysEx writes use `.withResponse`; realtime CC may use `.withoutResponse` only when fake characteristic supports it.
  - [ ] Oversized SysEx chunks are rejected or split before exceeding `maximumWriteValueLength(for:)`.

  **QA Scenarios**:

  ```
  Scenario: CC formatting and rate limiting pass
    Tool: Bash
    Steps: Run `swift test -Xswiftc -warnings-as-errors --filter MIDIManagerTests`.
    Expected: Tests pass; logs show no warnings; rate-limit test observes >=10ms simulated interval.
    Evidence: .sisyphus/evidence/task-4-midi-happy.log

  Scenario: Disconnect cancels pending queue
    Tool: Bash
    Steps: Run `swift test -Xswiftc -warnings-as-errors --filter MIDIQueueCancelsOnDisconnect`.
    Expected: Test passes; pending fake writes are not delivered after disconnect event.
    Evidence: .sisyphus/evidence/task-4-midi-disconnect.log
  ```

  **Commit**: NO | Message: N/A | Files: `Sources/MightierCore/**`, `Sources/MightierBLE/**`, `Tests/**`.

- [x] 5. Implement firmware-based device detection and Mighty Air profile activation

  **What to do**: Add `DeviceDetectionService` that requests firmware on connect, parses firmware response, identifies Mighty Air-compatible BLE names/product IDs, stores `ConnectedDeviceProfile`, displays name/firmware in view model state, and handles unknown devices gracefully. Use Flutter connection-step order as fixture reference: request firmware, request preset 0, request manual/system data, request USB settings where relevant; v1 may record unsupported follow-up steps as no-op if not needed for MVP but tests must document them.
  **Must NOT do**: Do not implement full multi-amp support. Do not crash or hide UI on unknown device.

  **Recommended Agent Profile**:
  - Category: `unspecified-high` - Reason: connects BLE/MIDI with domain profile and UI state.
  - Skills: [`tdd`] - Firmware parse and unknown-device tests required.
  - Omitted: [`visual-engineering`] - UI display wiring happens later.

  **Parallelization**: Can Parallel: YES | Wave 2 | Blocks: 6,7,8 | Blocked By: 2,3,4

  **References**:
  - PRD: `AGENTS.md:73-83` - device detection acceptance criteria.
  - Flutter: `/tmp/mightier_amp/lib/bluetooth/NuxDeviceControl.dart` - connection flow and device selection.
  - Flutter: `/tmp/mightier_amp/lib/bluetooth/devices/communication/plugAirCommunication.dart` - firmware response handling and connection steps.
  - Flutter: `/tmp/mightier_amp/lib/bluetooth/devices/NuxMightyPlugAir.dart` - Mighty Air BLE names/product IDs.

  **Acceptance Criteria**:
  - [ ] Tests parse fixture firmware byte at response index used by Flutter (`data[9]`) and update firmware version.
  - [ ] Tests identify BLE names `NUX MIGHTY PLUG`, `NUX MIGHTY AIR`, and `NUX NGA-10W` as Mighty Air-compatible.
  - [ ] Unknown device test returns `.unknownDevice` with display name and safe limited UI state.
  - [ ] Device profile is stored in app state after successful detection.

  **QA Scenarios**:

  ```
  Scenario: Mighty Air firmware response activates profile
    Tool: Bash
    Steps: Run `swift test -Xswiftc -warnings-as-errors --filter DeviceDetectionMightyAirHappyPath`.
    Expected: Test passes; connected profile is `MightyAirProfile`; firmware version is displayed in state.
    Evidence: .sisyphus/evidence/task-5-device-happy.log

  Scenario: Unknown device remains safe
    Tool: Bash
    Steps: Run `swift test -Xswiftc -warnings-as-errors --filter DeviceDetectionUnknownDevice`.
    Expected: Test passes; no Mighty Air editor is activated; state exposes graceful unknown-device message.
    Evidence: .sisyphus/evidence/task-5-device-unknown.log
  ```

  **Commit**: NO | Message: N/A | Files: `Sources/MightierCore/**`, `Sources/MightierBLE/**`, `Tests/**`.

- [x] 6. Implement preset dump, parse, load, and save-to-device protocol

  **What to do**: Implement `PresetDataIndexPlugAir`, preset chunk assembler, binary-to-model parser, model-to-binary encoder, channel enum A/B/C/D plus Flutter's 7-channel reference handling as a compatibility detail, request preset dump SysEx, save-to-device command path, load channel path, confirmation state for overwrite, and tests for corrupted/truncated/out-of-order preset chunks. UI confirmation is state only here; modal UI comes later.
  **Must NOT do**: Do not write presets to hardware without explicit confirmation state. Do not claim save/load complete without hardware QA or `blocked-by-hardware`.

  **Recommended Agent Profile**:
  - Category: `deep` - Reason: binary protocol parsing has high bug risk.
  - Skills: [`tdd`] - Fixture and corruption tests required.
  - Omitted: [`visual-engineering`] - No user-facing UI yet.

  **Parallelization**: Can Parallel: YES | Wave 2 | Blocks: 7,9,10,11 | Blocked By: 2,4,5

  **References**:
  - PRD: `AGENTS.md:109-119` - preset save/load acceptance criteria.
  - Flutter: `/tmp/mightier_amp/lib/bluetooth/devices/NuxConstants.dart` - `PresetDataIndexPlugAir` indexes.
  - Flutter: `/tmp/mightier_amp/lib/bluetooth/devices/presets/Preset.dart` - binary/model/QR setup methods.
  - Flutter: `/tmp/mightier_amp/lib/bluetooth/devices/communication/plugAirCommunication.dart` - preset chunk handling.

  **Acceptance Criteria**:
  - [ ] Tests map Plug Air preset indexes: gate `0...2`, EFX `3...7`, amp `8...15`, cabinet `16...18`, modulation `19...23`, delay `24...28`, reverb `29...33`.
  - [ ] Tests assemble multi-chunk preset data using total/current nibble semantics from Flutter reference.
  - [ ] Tests reject missing, duplicate, out-of-order, truncated, and invalid-length chunks with recoverable errors.
  - [ ] Save-to-device API requires confirmation token/state before queueing destructive write.
  - [ ] Channel selector supports user-visible A/B/C/D for Mighty Air v1.

  **QA Scenarios**:

  ```
  Scenario: Preset dump fixture parses to model and back
    Tool: Bash
    Steps: Run `swift test -Xswiftc -warnings-as-errors --filter PresetProtocolRoundTrip`.
    Expected: Test passes; encoded data matches original fixture bytes for known supported fields.
    Evidence: .sisyphus/evidence/task-6-preset-happy.log

  Scenario: Corrupted preset chunk is recoverable
    Tool: Bash
    Steps: Run `swift test -Xswiftc -warnings-as-errors --filter PresetChunkCorruptionHandling`.
    Expected: Test passes; parser returns validation error and app state remains usable.
    Evidence: .sisyphus/evidence/task-6-preset-error.log
  ```

  **Commit**: NO | Message: N/A | Files: `Sources/MightierCore/**`, `Sources/MightierBLE/**`, `Tests/**`.

- [x] 7. Implement effects chain and parameter control view models

  **What to do**: Implement `EffectsChainViewModel`, `EffectSlotViewModel`, `ParameterControlViewModel`, native value range mapping, selected-slot state, slot enable toggles, effect type switching for switchable slots, non-switchable amp/cabinet behavior per Flutter, batch-send-on-slider-release semantics, realtime update command generation through `MIDIManager`, and offline/fake MIDI mode for tests.
  **Must NOT do**: Do not send MIDI on every slider tick. Do not allow switching non-switchable amp/cab slots if Flutter profile marks them non-switchable. Do not show unsupported slots.

  **Recommended Agent Profile**:
  - Category: `visual-engineering` - Reason: bridges domain behavior and UI-ready state.
  - Skills: [`tdd`] - View model behavior and MIDI emission require tests.
  - Omitted: [`refactoring-ui`] - Visual polish happens in Task 12.

  **Parallelization**: Can Parallel: YES | Wave 3 | Blocks: 8 | Blocked By: 2,4,5,6

  **References**:
  - PRD: `AGENTS.md:85-107` - effects chain and parameter control requirements.
  - Flutter: `/tmp/mightier_amp/lib/bluetooth/devices/presets/PlugAirPreset.dart` - effect lists and switchability.
  - Flutter: `/tmp/mightier_amp/lib/bluetooth/devices/effects/NoiseGate.dart` - parameter pattern example.
  - Flutter: `/tmp/mightier_amp/lib/bluetooth/devices/effects/plug_air/EFX.dart` - EFX parameters.
  - Flutter: `/tmp/mightier_amp/lib/bluetooth/devices/effects/plug_air/Amps.dart` and `Ampsv2.dart` - amp parameters.

  **Acceptance Criteria**:
  - [ ] View model exposes exactly 7 slot view models in Mighty Air order.
  - [ ] Tests prove selecting a slot exposes its parameter names/ranges/current values.
  - [ ] Tests prove slider drag updates local state without sending MIDI until release.
  - [ ] Tests prove release sends one MIDI command per changed parameter.
  - [ ] Tests prove amp/cabinet type switching is disabled when profile marks them non-switchable.
  - [ ] Failure tests prove invalid parameter/range values surface validation errors without MIDI writes.

  **QA Scenarios**:

  ```
  Scenario: Parameter release emits a single MIDI write
    Tool: Bash
    Steps: Run `swift test -Xswiftc -warnings-as-errors --filter ParameterControlSendsOnReleaseOnly`.
    Expected: Test passes; fake MIDI manager receives zero writes during drag and one write on release.
    Evidence: .sisyphus/evidence/task-7-parameters-happy.log

  Scenario: Unsupported slot switch is blocked
    Tool: Bash
    Steps: Run `swift test -Xswiftc -warnings-as-errors --filter NonSwitchableSlotsCannotChangeType`.
    Expected: Test passes; amp/cabinet switching returns validation error and does not emit MIDI.
    Evidence: .sisyphus/evidence/task-7-switch-error.log
  ```

  **Commit**: NO | Message: N/A | Files: `Sources/MightierCore/**`, `MightierAmp/ViewModels/**`, `Tests/**`.

- [x] 8. Build SwiftUI connection, device list, effects editor, and parameter editor UI

  **What to do**: Create the main SwiftUI UI: sidebar/device list with RSSI, connection status, scan/connect/disconnect buttons, connected device/firmware display, 7-slot effects chain, active/bypassed visual states, effect type pickers for switchable slots, selected-slot parameter sliders with value labels, save/load channel selector A/B/C/D, confirmation modal for overwrite, and fallback unknown-device/permission/error states. Use `@StateObject`/dependency injection at app boundary for long-lived managers.
  **Must NOT do**: Do not create skeuomorphic amp UI. Do not use custom knobs. Do not bypass view models by calling BLE/MIDI directly from views.

  **Recommended Agent Profile**:
  - Category: `visual-engineering` - Reason: native macOS UI implementation.
  - Skills: [`refactoring-ui`] - Visual hierarchy, spacing, and native-feeling layout.
  - Omitted: [`agent-browser`] - Native app, not browser UI.

  **Parallelization**: Can Parallel: YES | Wave 3 | Blocks: 12 | Blocked By: 3,5,7

  **References**:
  - PRD: `AGENTS.md:49-59` - scan/connect UI.
  - PRD: `AGENTS.md:85-107` - effects and parameter UI.
  - PRD: `AGENTS.md:109-119` - channel selector and save confirmation.
  - Apple: `https://developer.apple.com/documentation/swiftui/app` - SwiftUI app lifecycle.
  - Apple: `https://developer.apple.com/documentation/swiftui/commands` - commands/menu integration later.

  **Acceptance Criteria**:
  - [ ] Xcode UI tests launch the app with fake services and verify device list, scan button, connect button, 7 slots, parameter sliders, and overwrite confirmation exist with accessibility identifiers.
  - [ ] UI shows permission/powered-off/error states from fake app model.
  - [ ] UI never presents Compressor/EQ for Mighty Air v1.
  - [ ] `xcodebuild -project MightierAmp.xcodeproj -scheme MightierAmp -configuration Debug test` exits `0`.

  **QA Scenarios**:

  ```
  Scenario: Fake connected Mighty Air shows editor
    Tool: Bash
    Steps: Run `xcodebuild -project MightierAmp.xcodeproj -scheme MightierAmp -configuration Debug test -only-testing:MightierAmpUITests/EditorShowsMightyAirChain`.
    Expected: UI test passes; finds 7 effect slot elements and firmware label.
    Evidence: .sisyphus/evidence/task-8-ui-happy.log

  Scenario: Bluetooth powered off state is actionable
    Tool: Bash
    Steps: Run `xcodebuild -project MightierAmp.xcodeproj -scheme MightierAmp -configuration Debug test -only-testing:MightierAmpUITests/BluetoothPoweredOffMessage`.
    Expected: UI test passes; message explains Bluetooth is off and scan/connect controls are disabled.
    Evidence: .sisyphus/evidence/task-8-ui-error.log
  ```

  **Commit**: NO | Message: N/A | Files: `MightierAmp/**`, `Tests/MightierAmpUITests/**`.

- [x] 9. Implement local preset storage, sidebar list, search, and delete

  **What to do**: Implement `PresetStorageService` in `MightierStorage` using Application Support path `MightierAmp/presets/`, UUID-based filenames, atomic writes, sanitized display names, ISO8601 dates, category metadata, schema/version field, corrupted JSON skip/recoverable errors, unknown field preservation where possible, and view model/UI for preset sidebar, search/filter by name, delete, save current preset locally, quit/reopen persistence tests.
  **Must NOT do**: Do not store files in Documents. Do not use preset names as filenames. Do not crash on one corrupted preset file.

  **Recommended Agent Profile**:
  - Category: `unspecified-high` - Reason: persistence correctness and UI list integration.
  - Skills: [`tdd`] - File-system tests with temp directories required.
  - Omitted: [`visual-engineering`] - Basic UI integration only; polish later.

  **Parallelization**: Can Parallel: YES | Wave 3 | Blocks: 10,11,12 | Blocked By: 2,6

  **References**:
  - PRD: `AGENTS.md:121-131` - local preset storage requirements.
  - Flutter: `/tmp/mightier_amp/lib/platform/presetsStorage.dart` - Flutter storage envelope/export shapes.
  - Apple: `https://developer.apple.com/documentation/foundation/filemanager/searchpathdirectory/applicationsupportdirectory` - Application Support directory.

  **Acceptance Criteria**:
  - [ ] Tests write/read/delete presets in an injected temporary Application Support root.
  - [ ] Tests prove filenames are UUID-based and display names are sanitized.
  - [ ] Tests prove corrupted JSON file is skipped and surfaced as recoverable error while valid presets still load.
  - [ ] UI test verifies saved preset appears after simulated app model reload.
  - [ ] Search/filter matches by preset name case-insensitively.

  **QA Scenarios**:

  ```
  Scenario: Save and reload local preset
    Tool: Bash
    Steps: Run `swift test -Xswiftc -warnings-as-errors --filter PresetStorageSaveReloadDelete`.
    Expected: Test passes; saved preset reloads with same UUID/name/category/date; delete removes file.
    Evidence: .sisyphus/evidence/task-9-storage-happy.log

  Scenario: Corrupted preset file does not break library
    Tool: Bash
    Steps: Run `swift test -Xswiftc -warnings-as-errors --filter PresetStorageSkipsCorruptedFile`.
    Expected: Test passes; valid preset loads and recoverable corruption warning is emitted.
    Evidence: .sisyphus/evidence/task-9-storage-error.log
  ```

  **Commit**: NO | Message: N/A | Files: `Sources/MightierStorage/**`, `Tests/MightierStorageTests/**`, `MightierAmp/**`.

- [x] 10. Implement Flutter-compatible preset import/export JSON flows

  **What to do**: Implement import/export services and SwiftUI file dialog adapters. Support single export shape `{ "type": "preset-single", "data": preset }`, multiple export shape `{ "type": "preset-multiple", "data": [preset...] }`, local library envelope `{ "Version": 2, "Categories": [...] }`, missing `product_id` compatibility fallback to `mighty_plug_air`, preview-before-import state, validation errors, user cancel handling, and local library insert after confirmation.
  **Must NOT do**: Do not require persistent security-scoped bookmarks. Do not silently import invalid presets. Do not design a cleaner incompatible JSON format for v1.

  **Recommended Agent Profile**:
  - Category: `unspecified-high` - Reason: compatibility and file dialog error handling.
  - Skills: [`tdd`] - Golden JSON fixtures required.
  - Omitted: [`visual-engineering`] - Functional file flows first.

  **Parallelization**: Can Parallel: YES | Wave 3 | Blocks: 11,12 | Blocked By: 2,6,9

  **References**:
  - PRD: `AGENTS.md:133-143` - import/export requirements.
  - Flutter: `/tmp/mightier_amp/lib/bluetooth/devices/NuxDevice.dart` - `presetToJson` and `presetFromJson`.
  - Flutter: `/tmp/mightier_amp/lib/platform/presetsStorage.dart` - export/import wrapper shapes.
  - Apple: `https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.security.files.user-selected.read-write` - sandbox user-selected files.

  **Acceptance Criteria**:
  - [ ] Tests parse Flutter-compatible single and multiple export fixtures.
  - [ ] Tests export a Swift preset to JSON that re-parses to equivalent model.
  - [ ] Tests handle missing `product_id` by defaulting to `mighty_plug_air`.
  - [ ] Tests reject malformed JSON, wrong `type`, missing data, unsupported product, and user-canceled dialog states.
  - [ ] UI test verifies import preview appears before library insertion.

  **QA Scenarios**:

  ```
  Scenario: Export then import round-trips preset
    Tool: Bash
    Steps: Run `swift test -Xswiftc -warnings-as-errors --filter PresetImportExportRoundTrip`.
    Expected: Test passes; exported JSON imports to equivalent preset including unknown preserved fields where supported.
    Evidence: .sisyphus/evidence/task-10-import-export-happy.log

  Scenario: Invalid import shows recoverable error
    Tool: Bash
    Steps: Run `swift test -Xswiftc -warnings-as-errors --filter PresetImportRejectsInvalidJSON`.
    Expected: Test passes; import returns validation error and library count remains unchanged.
    Evidence: .sisyphus/evidence/task-10-import-export-error.log
  ```

  **Commit**: NO | Message: N/A | Files: `Sources/MightierStorage/**`, `MightierAmp/**`, `Tests/**`.

- [x] 11. Implement QR preset generation, decode, camera scan, and image import

  **What to do**: Implement `MightierQR` with CoreImage QR generation, nearest-neighbor scaling, correction level default `Q`, QR payload validation for `nux://MightyAmp:`, base64 decode, preset JSON/binary conversion through compatibility layer, image import decode, live camera scanning with permission gate, denied/no-camera fallback to image import, multiple/no QR handling, payload-too-large error, and SwiftUI modal for display/scan/import.
  **Must NOT do**: Do not add QR libraries. Do not treat QR decode success as preset validity. Do not make camera permission mandatory for QR import.

  **Recommended Agent Profile**:
  - Category: `deep` - Reason: QR involves privacy, payload compatibility, and decode edge cases.
  - Skills: [`tdd`] - Fixture-driven encode/decode tests required.
  - Omitted: [`agent-browser`] - Native app QR, not web.

  **Parallelization**: Can Parallel: YES | Wave 3 | Blocks: 12 | Blocked By: 2,9,10

  **References**:
  - PRD: `AGENTS.md:145-155` - QR sharing requirements.
  - Flutter: `/tmp/mightier_amp/plugins/qr_utils-0.1.5/lib/qr_utils.dart` - QR prefix, base64 payload, error cases.
  - Flutter: `/tmp/mightier_amp/lib/bluetooth/devices/NuxDevice.dart` - `jsonToQR` and `channelToQR`.
  - Apple: `https://developer.apple.com/documentation/coreimage/ciqrcodegenerator` - QR generation.
  - Apple: `https://developer.apple.com/documentation/avfoundation/avcapturedevice/requestaccess(for:completionhandler:)` - camera permission.
  - Apple: `https://developer.apple.com/documentation/vision/vndetectbarcodesrequest` - barcode/QR detection.

  **Acceptance Criteria**:
  - [ ] Tests generate QR image from fixture preset without interpolation blur.
  - [ ] Tests decode QR payload with prefix `nux://MightyAmp:` and validate preset before adding to library.
  - [ ] Tests reject unsupported prefix, invalid base64, wrong device, wrong firmware/version, invalid preset JSON, payload too large, no QR in image, and multiple QR ambiguity.
  - [ ] UI test verifies QR modal can display generated QR and camera-denied state exposes `Import QR Image…` fallback.
  - [ ] Info.plist/entitlements from Task 1 are still present.

  **QA Scenarios**:

  ```
  Scenario: QR round-trip imports preset
    Tool: Bash
    Steps: Run `swift test -Xswiftc -warnings-as-errors --filter QRGenerationDecodeRoundTrip`.
    Expected: Test passes; decoded preset equals source fixture and validation succeeds before library insert.
    Evidence: .sisyphus/evidence/task-11-qr-happy.log

  Scenario: Camera denied falls back to image import
    Tool: Bash
    Steps: Run `xcodebuild -project MightierAmp.xcodeproj -scheme MightierAmp -configuration Debug test -only-testing:MightierAmpUITests/QRCameraDeniedShowsImportFallback`.
    Expected: UI test passes; camera error is visible and `Import QR Image…` control exists.
    Evidence: .sisyphus/evidence/task-11-qr-error.log
  ```

  **Commit**: NO | Message: N/A | Files: `Sources/MightierQR/**`, `MightierAmp/**`, `Tests/**`.

- [x] 12. Complete native macOS UI polish, commands, status item, accessibility, and app icon

  **What to do**: Add native menu commands for scan/connect/disconnect/import/export/save preset/show QR/settings, keyboard shortcuts, status bar item with quick connection status and connect/disconnect affordance, responsive split layout at multiple window sizes, dark mode support via semantic colors, App icon in `Assets.xcassets`, VoiceOver labels/hints for major controls, focus order, and final user-facing error copy for BLE/file/QR failures.
  **Must NOT do**: Do not introduce custom visual frameworks, skeuomorphic controls, or ornamental animations. Do not expand status item beyond quick status/actions.

  **Recommended Agent Profile**:
  - Category: `visual-engineering` - Reason: final native UI polish and accessibility.
  - Skills: [`refactoring-ui`, `ux-copy`] - Polished layout and clear error/permission copy.
  - Omitted: [`interface-craft`] - No advanced animation required.

  **Parallelization**: Can Parallel: NO | Wave 4 | Blocks: Final Verification | Blocked By: 8,9,10,11

  **References**:
  - PRD: `AGENTS.md:157-168` - UI polish and layout requirements.
  - PRD: `AGENTS.md:31-33` - visual inspection and accessibility checks for UI stories.
  - Apple: `https://developer.apple.com/documentation/swiftui/commands` - menu commands.
  - Apple: `https://developer.apple.com/documentation/swiftui/settings` - settings scene.

  **Acceptance Criteria**:
  - [ ] UI tests verify menu commands and keyboard shortcuts trigger fake app actions.
  - [ ] UI tests verify major controls have accessibility identifiers/labels.
  - [ ] UI tests verify responsive layout at small/default/large window sizes using fake app data.
  - [ ] Dark mode snapshot or UI test verifies no hard-coded unreadable color assumptions.
  - [ ] `Assets.xcassets` contains app icon set and Xcode build succeeds.
  - [ ] Status bar item exposes current connection status and connect/disconnect action.

  **QA Scenarios**:

  ```
  Scenario: Menu and shortcut actions are wired
    Tool: Bash
    Steps: Run `xcodebuild -project MightierAmp.xcodeproj -scheme MightierAmp -configuration Debug test -only-testing:MightierAmpUITests/MenuCommandsTriggerFakeActions`.
    Expected: UI test passes; scan/import/export/save/show QR commands trigger expected fake actions.
    Evidence: .sisyphus/evidence/task-12-menu-happy.log

  Scenario: Accessibility labels cover primary workflow
    Tool: Bash
    Steps: Run `xcodebuild -project MightierAmp.xcodeproj -scheme MightierAmp -configuration Debug test -only-testing:MightierAmpUITests/AccessibilityPrimaryWorkflow`.
    Expected: UI test passes; scan/connect/device list/effect slots/sliders/preset list/import/export/QR controls are discoverable by accessibility labels.
    Evidence: .sisyphus/evidence/task-12-accessibility.log
  ```

  **Commit**: NO | Message: N/A | Files: `MightierAmp/**`, `Tests/MightierAmpUITests/**`.

## Final Verification Wave (MANDATORY — after ALL implementation tasks)

> 4 review agents run in PARALLEL. ALL must APPROVE. Present consolidated results to user and get explicit "okay" before completing.
> **Do NOT auto-proceed after verification. Wait for user's explicit approval before marking work complete.**
> **Never mark F1-F4 as checked before getting user's okay.** Rejection or user feedback -> fix -> re-run -> present again -> wait for okay.

- [x] F1. Plan Compliance Audit — oracle
  - Verify every AGENTS.md user story US-001 through US-011 is addressed or explicitly scoped with a v1 guardrail.
  - Verify no prohibited scope was implemented.
  - Verify acceptance evidence paths exist for all tasks.
- [x] F2. Code Quality Review — unspecified-high
  - Verify module boundaries, dependency direction, CoreBluetooth injection, no third-party dependencies, no warnings, and no AI slop patterns.
  - Run `swift build -Xswiftc -warnings-as-errors`, `swift test -Xswiftc -warnings-as-errors`, and `xcodebuild -project MightierAmp.xcodeproj -scheme MightierAmp -configuration Debug SWIFT_TREAT_WARNINGS_AS_ERRORS=YES build`.
- [x] F3. Real Manual QA — unspecified-high
  - If Mighty Air hardware is available: run scan, connect, discover characteristic, read firmware, change a safe parameter, save/load a preset, disconnect/reconnect, generate/import QR, and capture logs/screenshots to `.sisyphus/evidence/f3-hardware-qa/`.
  - If hardware unavailable: create `.sisyphus/evidence/f3-hardware-qa/blocked-by-hardware.md` with exact steps, required hardware, and expected observations.
- [x] F4. Scope Fidelity Check — deep
  - Verify Mighty Air v1 uses 7 slots only.
  - Verify Compressor/EQ are absent from v1 UI but extension points exist in `DeviceProfile`.
  - Verify no CoreMIDI endpoint, USB MIDI, multi-amp management, cloud, accounts, or DAW integration was added.

## Commit Strategy

- Current directory is not a git repo; implementation agents must not initialize git or commit unless the user explicitly requests it.
- If the user later initializes git and asks for commits, use one commit per completed task with conventional messages such as `feat(core): add mighty air profile fixtures` or `feat(ble): add scan and connect state machine`.
- Never commit hardware QA logs that contain private device identifiers unless reviewed and sanitized.

## Success Criteria

- App builds and tests with warnings as errors through SwiftPM and Xcode.
- App launches as a native macOS SwiftUI app with privacy strings and sandbox entitlements.
- Fake BLE tests validate all connection and error states.
- Real hardware QA is passed or explicitly blocked with evidence.
- Flutter-compatible JSON and QR fixtures round-trip.
- UI supports the full Mighty Air v1 workflow: scan/connect, identify device, edit 7-slot chain, adjust parameters, save/load device preset, manage local presets, import/export JSON, share/import QR, and use native macOS menus/status item/accessibility.
