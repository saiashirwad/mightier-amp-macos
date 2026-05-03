# Electron + React Rewrite for Mightier Amp

## TL;DR
> **Summary**: Rewrite the existing macOS Swift/SwiftUI Mightier Amp app as an Electron + React + TypeScript desktop app while keeping the current Swift app side-by-side until strict parity gates pass. Production BLE remains native via a signed Swift CoreBluetooth helper supervised by Electron main; React is an isolated renderer behind typed preload APIs.
> **Deliverables**:
> - `electron/` Electron Forge + React + TypeScript app with secure main/preload/renderer separation.
> - `electron/native/MightierBLEHelper/` Swift helper process for CoreBluetooth BLE MIDI control.
> - Ported domain/storage/QR/protocol behavior and parity fixtures from existing Swift modules/tests.
> - Mocked BLE automation, hardware-gated Mighty Air QA, macOS packaging/signing/notarization path.
> - Side-by-side parity matrix and cutover gates; existing Swift app remains untouched until final approval.
> **Effort**: XL
> **Parallel**: YES - 6 waves
> **Critical Path**: Task 1 + Task 2 + Task 3 → Task 5 → Task 6 → Task 9 → Task 10 → Task 13 → Task 14 → Task 17 → Final Verification

## Context
### Original Request
Create a plan to rewrite this app entirely in Electron and React.

### Interview Summary
- Platform: macOS only.
- Feature parity: strict parity with current Swift app for the first Electron milestone.
- BLE boundary: Swift helper process using CoreBluetooth; no production Web Bluetooth control path.
- IPC: Electron main launches/supervises helper; helper protocol is typed JSON-lines over stdio; stdout is protocol-only and logs go to stderr.
- Renderer security: React renderer has no Node/Electron/BLE access; only a typed validated preload bridge.
- Verification: TDD parity; port current behavior tests and fixtures before implementation slices; use mocked BLE for CI and environment-gated Mighty Air hardware QA.
- Cutover: keep Swift app side-by-side as executable reference until Electron passes all parity gates.

### Research Summary
- Current modules: `Sources/MightierCore`, `Sources/MightierBLE`, `Sources/MightierStorage`, `Sources/MightierQR`, plus app target `MightierAmp`.
- App entry/composition: `MightierAmp/MightierAmpApp.swift`, `MightierAmp/App/AppModel.swift`.
- UI surfaces: `MightierAmp/Views/ContentView.swift`, `ConnectionStatusView.swift`, `DeviceListView.swift`, `PresetSidebarView.swift`, `EffectsChainView.swift`, `ParameterEditorView.swift`, `ChannelSelectorView.swift`, `SaveConfirmationView.swift`, `QRCodeViews.swift`, `SupportViews.swift`.
- View models: `MightierAmp/ViewModels/EffectsChainViewModel.swift`, `EffectSlotViewModel.swift`, `ParameterControlViewModel.swift`, `PresetSidebarViewModel.swift`.
- BLE flow: `Sources/MightierBLE/BLEAbstractions.swift`, `CoreBluetoothAdapters.swift`, `BLEManager.swift`, `MIDIWriteQueue.swift`, `MIDIManager.swift`, `DeviceDetectionService.swift`, parsers.
- Domain fixtures/tests: `Tests/Fixtures/FlutterCompatibility`, `Tests/MightierCoreTests`, `Tests/MightierBLETests`, `Tests/MightierStorageTests`, `Tests/MightierQRTests`, `Tests/MightierAmpTests`.
- Existing docs/plans: `.sisyphus/plans/mightier-amp-macos-v1.md`, `.sisyphus/notepads/mightier-amp-macos-v1/*`, `.sisyphus/evidence/f3-hardware-qa/blocked-by-hardware.md`.

### Oracle Review (gaps addressed)
- Helper protocol must be versioned and specified before UI work.
- Helper signing, embedding, notarization, and Bluetooth permissions must be tested early.
- BLE lifecycle fidelity is the main rewrite risk: scan/connect/discover/notify/write queue/reconnect/crash recovery.
- Known Swift composition gap must be fixed in Electron: parameter edits must emit live MIDI writes, unlike current `EffectsChainViewModel(..., midiManager: nil)` path in `MightierAmp/App/AppModel.swift`.

### Metis Review (gaps addressed)
- Add blocking parity matrix before implementation slices.
- Explicitly exclude redesign, cross-platform parity, CoreMIDI, new amp models, telemetry/sync, and Swift removal before parity.
- Add data compatibility fixtures for saved presets, import/export JSON, QR payloads, corrupt/unknown-field cases.
- Add helper crash/restart semantics, malformed JSON handling, BLE permission/power-off failures, write queue saturation, storage failures, and QR/image edge cases.

## Work Objectives
### Core Objective
Produce a macOS Electron + React replacement for Mightier Amp with strict feature, behavior, data, BLE, and packaging parity against the existing Swift app, while retaining the Swift app as executable reference until all gates pass.

### Deliverables
- Side-by-side Electron app under `electron/`.
- Swift BLE helper under `electron/native/MightierBLEHelper/`.
- TypeScript ports/adapters for Mighty Air domain model, MIDI protocol, preset parser/export, storage, and QR behavior.
- React renderer parity for all existing SwiftUI user-visible workflows.
- Secure IPC/preload bridge and helper protocol schemas.
- Automated tests, parity fixtures, mocked BLE e2e, hardware-gated QA runner, and macOS package/sign/notarize path.

### Definition of Done (verifiable conditions with commands)
- `swift test -Xswiftc -warnings-as-errors` exits `0` for the existing Swift spec.
- `swift build -Xswiftc -warnings-as-errors` exits `0` for existing Swift package.
- `npm --prefix electron test` exits `0`.
- `npm --prefix electron run test:protocol` exits `0`.
- `npm --prefix electron run test:parity` exits `0`.
- `npm --prefix electron run test:e2e` exits `0` with mocked helper.
- `npm --prefix electron run build` exits `0`.
- `npm --prefix electron run package:mac` exits `0` and produces a macOS app bundle containing the helper.
- `MIGHTIER_HARDWARE_QA=1 npm --prefix electron run test:hardware` exits `0` when configured with Mighty Air hardware; without env/device, emits machine-readable `SKIPPED_HARDWARE_QA` evidence rather than silently passing.

### Must Have
- Strict parity with current app behavior and fixtures.
- Mighty Air BLE MIDI service `03b80e5a-ede8-4b33-a751-6ce34ec4c700` and MIDI characteristic `7772e5db-3868-4112-a1a9-f2669d106bf3` preserved.
- 7-slot Mighty Air effects chain: Gate → EFX → Amp → Cabinet → Modulation → Delay → Reverb.
- Live parameter commits route to helper/MIDI write queue.
- Typed helper protocol and typed preload API with runtime validation.
- Existing Swift app and tests remain usable until Electron parity is approved.

### Must NOT Have
- MUST NOT redesign UX beyond necessary Electron implementation.
- MUST NOT add Windows/Linux parity in milestone 1.
- MUST NOT remove or replace the Swift app before all parity gates pass and user approves.
- MUST NOT introduce CoreMIDI/USB/cloud/multi-amp/9-slot generic editor unless already present in current Swift behavior.
- MUST NOT change preset schema without compatibility fixtures and migration tests.
- MUST NOT expose raw `ipcRenderer`, `ipcMain`, `fs`, `shell`, helper process handles, or BLE/native APIs to React.
- MUST NOT use `nodeIntegration: true` or disable `contextIsolation`.
- MUST NOT treat hardware QA as a substitute for deterministic mocked tests.

## Verification Strategy
> ZERO HUMAN INTERVENTION - all verification is agent-executed.
- Test decision: TDD parity using Swift tests as executable spec, TypeScript/Vitest for domain/protocol/storage/QR/preload/main, Swift Testing or XCTest-compatible tests for helper, Playwright Electron for UI with mocked helper.
- QA policy: Every task has agent-executed scenarios.
- Hardware policy: Hardware QA is environment-gated and produces explicit pass/skip evidence.
- Evidence: `.sisyphus/evidence/task-{N}-{slug}.{ext}`.

## Execution Strategy
### Parallel Execution Waves
> Target: 5-8 tasks per wave. <3 per wave (except final) = under-splitting.
> Extract shared dependencies as Wave-1 tasks for max parallelism.

Wave 1: Tasks 1-4 — parity contract, scaffold/tooling, helper protocol, fixture migration.
Wave 2: Tasks 5-8 — Swift helper BLE core, Electron main/preload supervisor, domain/storage/QR ports.
Wave 3: Tasks 9-12 — React shell and parity UI slices with mocked helper.
Wave 4: Tasks 13-15 — live MIDI write path, hardware QA runner, packaging/sign/notarization.
Wave 5: Tasks 16-17 — CI/release gates and side-by-side cutover documentation.
Wave 6: Final Verification Wave F1-F4.

### Dependency Matrix (full, all tasks)
| Task | Depends On | Blocks |
|---|---|---|
| 1 Parity Contract | none | 4, 8, 9, 10, 11, 12, 16, 17 |
| 2 Electron Scaffold | none | 6, 9, 10, 11, 12, 13, 15, 16 |
| 3 Helper Protocol | none | 5, 6, 13, 14 |
| 4 Fixture Migration | 1 | 7, 8, 11, 12, 16 |
| 5 Swift Helper BLE Core | 3 | 6, 13, 14, 15 |
| 6 Main/Preload Supervisor | 2, 3, 5 | 9, 10, 11, 12, 13, 14 |
| 7 Domain/MIDI Port | 4 | 8, 10, 13, 16 |
| 8 Storage/QR Port | 1, 4, 7 | 11, 12, 16 |
| 9 React App Shell | 1, 2, 6 | 10, 11, 12 |
| 10 Connection/Editor UI | 1, 2, 6, 7, 9 | 13, 16 |
| 11 Preset Sidebar UI | 1, 2, 6, 8, 9 | 16 |
| 12 QR UI | 1, 2, 6, 8, 9 | 16 |
| 13 Live MIDI Integration | 3, 5, 6, 7, 10 | 14, 16 |
| 14 Hardware QA Runner | 3, 5, 6, 13 | 17 |
| 15 Packaging/Notarization | 2, 5 | 17 |
| 16 CI/Automation Gates | 1, 2, 4, 7, 8, 10, 11, 12, 13 | 17 |
| 17 Cutover/Release Gate | 1, 14, 15, 16 | F1-F4 |

### Agent Dispatch Summary (wave → task count → categories)
| Wave | Count | Categories |
|---|---:|---|
| 1 | 4 | writing, deep, unspecified-high |
| 2 | 4 | deep, unspecified-high |
| 3 | 4 | visual-engineering, deep |
| 4 | 3 | deep, macOS-focused unspecified-high |
| 5 | 2 | unspecified-high, writing |
| 6 | 4 | oracle, unspecified-high, deep |

## TODOs
> Implementation + Test = ONE task. Never separate.
> EVERY task MUST have: Agent Profile + Parallelization + QA Scenarios.

- [x] 1. Freeze the parity contract and matrix

  **What to do**: Create `electron/docs/parity-matrix.md` and `electron/docs/scope-guardrails.md`. The matrix must enumerate every current workflow and behavior: connection banner, scan/device list, connect/disconnect, preset sidebar search/save/delete/import/export, effects chain, parameter editor, channel selector, save confirmation, QR share/scan/image import, support/empty/error states, BLE device detection, MIDI write queue, preset protocol, storage, and Flutter-compatible QR/import/export. Include columns: Swift source path, existing test path, Electron target module/component, fixture, mocked BLE expectation, hardware QA required, acceptance command. Record milestone exclusions exactly from Must NOT Have.
  **Must NOT do**: Do not redesign workflows, remove Swift files, or mark any workflow "deferred" unless it is explicitly absent from current Swift behavior.

  **Recommended Agent Profile**:
  - Category: `writing` - documentation-heavy parity/spec work.
  - Skills: [`swift-development`] - needed to understand Swift package/test references.
  - Omitted: [`frontend-ui-ux`] - no UI implementation yet.

  **Parallelization**: Can Parallel: YES | Wave 1 | Blocks: tasks 4, 8, 9, 10, 11, 12, 16, 17 | Blocked By: none

  **References**:
  - Pattern: `.sisyphus/plans/mightier-amp-macos-v1.md` - original native app scope and completed task list.
  - Pattern: `.sisyphus/notepads/mightier-amp-macos-v1/decisions.md` - prior architecture decisions.
  - Pattern: `MightierAmp/Views/ContentView.swift` - main navigation workflow.
  - Pattern: `MightierAmp/Views/PresetSidebarView.swift` - preset workflow surface.
  - Pattern: `MightierAmp/Views/QRCodeViews.swift` - QR workflows.
  - Test: `Tests/MightierCoreTests/MightierCoreTests.swift` - core behavior spec.
  - Test: `Tests/MightierBLETests/MightierBLETests.swift` - BLE behavior spec.

  **Acceptance Criteria**:
  - [ ] `test -f electron/docs/parity-matrix.md && test -f electron/docs/scope-guardrails.md` exits `0`.
  - [ ] `grep -E "ContentView|PresetSidebarView|QRCodeViews|BLEManager|MIDIWriteQueue|PresetImportService|PresetExportService" electron/docs/parity-matrix.md` returns all listed anchors.
  - [ ] `grep -E "MUST NOT redesign|MUST NOT add Windows|MUST NOT remove.*Swift|MUST NOT expose.*React" electron/docs/scope-guardrails.md` returns all guardrails.

  **QA Scenarios**:
  ```
  Scenario: Happy path parity matrix covers required surfaces
    Tool: Bash
    Steps: Run `grep -c "|" electron/docs/parity-matrix.md` and `grep -E "Connection|Preset|Effects|Parameter|Channel|QR|BLE|Storage|Import|Export" electron/docs/parity-matrix.md`.
    Expected: Matrix has at least 20 table rows and all listed surface names appear.
    Evidence: .sisyphus/evidence/task-1-parity-matrix.txt

  Scenario: Failure path prevents scope creep
    Tool: Bash
    Steps: Run `grep -E "redesign|Windows|Linux|CoreMIDI|new amp|telemetry|sync" electron/docs/scope-guardrails.md`.
    Expected: Each term appears under explicit exclusion/guardrail language, not as planned feature work.
    Evidence: .sisyphus/evidence/task-1-scope-guardrails.txt
  ```

  **Commit**: YES | Message: `docs(electron): define rewrite parity contract` | Files: `electron/docs/parity-matrix.md`, `electron/docs/scope-guardrails.md`

- [x] 2. Scaffold secure Electron + React + TypeScript workspace

  **What to do**: Add `electron/` using Electron Forge's official Webpack + TypeScript template, React, Vitest + React Testing Library, and Playwright Electron. Required structure: `electron/package.json`, `electron/forge.config.ts`, `electron/tsconfig.json`, `electron/src/main`, `electron/src/preload`, `electron/src/renderer`, `electron/src/shared`, `electron/tests`. Scripts must include `test`, `test:unit`, `test:main`, `test:renderer`, `test:protocol`, `test:parity`, `test:e2e`, `build`, `package:mac`, and `test:hardware`. Configure Electron windows with `nodeIntegration: false`, `contextIsolation: true`, sandbox enabled, blocked navigation/new-window policy, and restrictive CSP.
  **Must NOT do**: Do not import Electron, Node, filesystem, or helper process APIs in renderer files. Do not add remote-code loading.

  **Recommended Agent Profile**:
  - Category: `deep` - new app architecture and tooling setup.
  - Skills: [`macos`] - package target and macOS app lifecycle considerations.
  - Omitted: [`Bluetooth`] - BLE implementation is not in scaffold.

  **Parallelization**: Can Parallel: YES | Wave 1 | Blocks: tasks 6, 9, 10, 11, 12, 13, 15, 16 | Blocked By: none

  **References**:
  - External: https://www.electronjs.org/docs/latest/tutorial/process-model - process model.
  - External: https://www.electronjs.org/docs/latest/tutorial/security - Electron security checklist.
  - External: https://www.electronforge.io/guides/framework-integration/react-with-typescript.md - Forge React TypeScript setup.

  **Acceptance Criteria**:
  - [ ] `npm --prefix electron test -- --runInBand` or project-equivalent exits `0`.
  - [ ] `npm --prefix electron run build` exits `0`.
  - [ ] Static check or test asserts `nodeIntegration === false`, `contextIsolation === true`, sandbox enabled, and navigation/new-window blocking configured.

  **QA Scenarios**:
  ```
  Scenario: Happy path Electron shell builds securely
    Tool: Bash
    Steps: Run `npm --prefix electron install`, `npm --prefix electron test`, and `npm --prefix electron run build`.
    Expected: All commands exit 0; generated app has main/preload/renderer bundles.
    Evidence: .sisyphus/evidence/task-2-electron-build.txt

  Scenario: Failure path renderer cannot access Node
    Tool: Playwright Electron
    Steps: Launch Electron app; evaluate `typeof window.require`, `typeof process`, and `window.electron` in renderer.
    Expected: `window.require` is `undefined`; Node process details are not exposed; no raw Electron API exists.
    Evidence: .sisyphus/evidence/task-2-renderer-isolation.json
  ```

  **Commit**: YES | Message: `feat(electron): scaffold secure react workspace` | Files: `electron/**`

- [x] 3. Define versioned Swift helper JSON-lines protocol

  **What to do**: Create protocol schemas and fixtures under `electron/src/shared/protocol/` and `electron/native/MightierBLEHelper/Sources/MightierBLEHelper/Protocol/`. Define handshake, request/response IDs, command messages (`scan.start`, `scan.stop`, `connect`, `disconnect`, `parameter.commit`, `channel.select`, `preset.read`, `preset.write`), events (`scan.result`, `connection.state`, `midi.inbound`, `device.profile`, `helper.health`), error envelope (`code`, `message`, `retryable`, `details`), cancellation/timeouts, helper shutdown, crash restart semantics, and unknown protocol version behavior. stdout must be protocol-only; logs/diagnostics must use stderr.
  **Must NOT do**: Do not allow free-form unversioned JSON, raw MIDI byte writes from renderer, or Swift logging to stdout.

  **Recommended Agent Profile**:
  - Category: `deep` - cross-runtime contract design.
  - Skills: [`Swift`, `Bluetooth`] - helper and BLE command semantics.
  - Omitted: [`frontend-ui-ux`] - no React UI work.

  **Parallelization**: Can Parallel: YES | Wave 1 | Blocks: tasks 5, 6, 13, 14 | Blocked By: none

  **References**:
  - Pattern: `Sources/MightierBLE/BLEState.swift` - BLE state/error concepts.
  - Pattern: `Sources/MightierBLE/MIDIManager.swift` - MIDI write operations to expose safely.
  - Pattern: `Sources/MightierBLE/DeviceDetectionService.swift` - handshake/detection operations.
  - API/Type: `Sources/MightierCore/MightyAirProfile.swift` - UUID/profile constants.
  - External: https://www.electronjs.org/docs/latest/tutorial/ipc - IPC concepts.

  **Acceptance Criteria**:
  - [ ] `npm --prefix electron run test:protocol` exits `0` with schema/fixture validation.
  - [ ] Protocol fixtures include valid handshake, invalid protocol version, malformed line, helper crash event, permission denied, Bluetooth off, write queue full, and parameter commit.
  - [ ] Swift helper test target validates the same fixture corpus or generated equivalent.

  **QA Scenarios**:
  ```
  Scenario: Happy path protocol round-trip
    Tool: Bash
    Steps: Run `npm --prefix electron run test:protocol -- --fixture handshake-valid`.
    Expected: TypeScript schema accepts fixture; Swift helper protocol decoder accepts same fixture; response includes matching request id and protocol version.
    Evidence: .sisyphus/evidence/task-3-protocol-roundtrip.txt

  Scenario: Failure path malformed stdout line
    Tool: Bash
    Steps: Run `npm --prefix electron run test:protocol -- --fixture malformed-line`.
    Expected: Parser rejects line with stable error code `PROTOCOL_MALFORMED_JSON`; supervisor does not forward raw payload to renderer.
    Evidence: .sisyphus/evidence/task-3-protocol-malformed.txt
  ```

  **Commit**: YES | Message: `feat(protocol): define helper ipc contract` | Files: `electron/src/shared/protocol/**`, `electron/native/MightierBLEHelper/**`

- [x] 4. Migrate parity fixtures and golden data

  **What to do**: Copy or generate Electron parity fixtures under `electron/fixtures/parity/` from `Tests/Fixtures/FlutterCompatibility` and representative current storage/QR/preset behavior. Include BLE UUIDs, SysEx, CC format, Mighty Air slot IDs, QR prefix/base64, preset JSON, storage envelope, invalid/corrupt presets, unknown future fields, missing fields, duplicate names, unsupported amp/effect values, QR image import cases, and export round-trip samples. Add tests that prove fixture corpus is loadable by Electron test code and traceable to source Swift fixtures.
  **Must NOT do**: Do not rewrite fixture semantics or normalize away compatibility-sensitive casing/field names such as Flutter envelope keys.

  **Recommended Agent Profile**:
  - Category: `unspecified-high` - fixture migration with compatibility traps.
  - Skills: [`Swift`] - understand current Swift fixture contracts.
  - Omitted: [`macos`] - not packaging-related.

  **Parallelization**: Can Parallel: NO | Wave 1 | Blocks: tasks 7, 8, 11, 12, 16 | Blocked By: task 1

  **References**:
  - Pattern: `Tests/Fixtures/FlutterCompatibility/*.json` - source fixture corpus.
  - Test: `Tests/MightierCoreTests/MightierCoreTests.swift` - protocol/QR fixture expectations.
  - Test: `Tests/MightierStorageTests/MightierStorageTests.swift` - storage/import/export expectations.
  - Test: `Tests/MightierQRTests/MightierQRTests.swift` - QR expectations.

  **Acceptance Criteria**:
  - [ ] `npm --prefix electron run test:parity -- --fixtures-only` exits `0`.
  - [ ] `find electron/fixtures/parity -type f` lists fixtures for BLE, MIDI, preset, storage, import/export, QR, invalid/corrupt, and unknown-field cases.
  - [ ] Fixture README maps each fixture to a Swift test or source path.

  **QA Scenarios**:
  ```
  Scenario: Happy path fixture corpus loads
    Tool: Bash
    Steps: Run `npm --prefix electron run test:parity -- --fixtures-only`.
    Expected: All fixture files parse and report source mapping to Swift fixture/test path.
    Evidence: .sisyphus/evidence/task-4-fixtures-load.txt

  Scenario: Failure path invalid preset remains invalid
    Tool: Bash
    Steps: Run `npm --prefix electron run test:parity -- --fixture invalid-preset`.
    Expected: Invalid preset fixture is rejected with expected validation error and is not auto-repaired.
    Evidence: .sisyphus/evidence/task-4-invalid-fixture.txt
  ```

  **Commit**: YES | Message: `test(electron): migrate parity fixtures` | Files: `electron/fixtures/parity/**`, `electron/tests/**`

- [x] 5. Build and test the Swift BLE helper core

  **What to do**: Add Swift helper package at `electron/native/MightierBLEHelper/` that wraps the current CoreBluetooth BLE/MIDI behavior behind the task-3 protocol. Preserve fakeable seams equivalent to `CentralManaging`, `PeripheralRepresenting`, `ServiceRepresenting`, `CharacteristicRepresenting`, and `BLEScheduler`. Implement scan by BLE MIDI service UUID, connect/discover/notify state machine, MIDI characteristic write routing, 10ms write queue spacing, device detection, firmware/preset request parsing, disconnect, helper shutdown, and stdout/stderr separation.
  **Must NOT do**: Do not import Electron/Node in Swift helper. Do not write logs to stdout. Do not require real hardware for unit tests.

  **Recommended Agent Profile**:
  - Category: `deep` - native BLE state machine and cross-process behavior.
  - Skills: [`Swift`, `Bluetooth`, `swift-development`] - CoreBluetooth and Swift testing/build discipline.
  - Omitted: [`frontend-ui-ux`] - no renderer work.

  **Parallelization**: Can Parallel: NO | Wave 2 | Blocks: tasks 6, 13, 14, 15 | Blocked By: task 3

  **References**:
  - Pattern: `Sources/MightierBLE/BLEAbstractions.swift` - fakeable BLE boundary.
  - Pattern: `Sources/MightierBLE/CoreBluetoothAdapters.swift` - production CoreBluetooth wrappers.
  - Pattern: `Sources/MightierBLE/BLEManager.swift` - scan/connect/discovery state machine.
  - Pattern: `Sources/MightierBLE/MIDIWriteQueue.swift` - 10ms MIDI write pacing.
  - Pattern: `Sources/MightierBLE/DeviceDetectionService.swift` - device detection handshake.
  - Test: `Tests/MightierBLETests/MightierBLETests.swift` - behavior cases to port.

  **Acceptance Criteria**:
  - [ ] `swift test --package-path electron/native/MightierBLEHelper -Xswiftc -warnings-as-errors` exits `0`.
  - [ ] Helper unit tests cover scan start/stop, no devices, duplicate devices, connect success, missing MIDI service, missing MIDI characteristic, permission denied, Bluetooth off, disconnect during write, queue saturation, helper shutdown, and stdout protocol-only behavior.
  - [ ] A local helper simulation command emits valid task-3 protocol JSON-lines and sends logs only to stderr.

  **QA Scenarios**:
  ```
  Scenario: Happy path mocked BLE connect and notify
    Tool: Bash
    Steps: Run `swift test --package-path electron/native/MightierBLEHelper --filter HelperBLEConnectionTests/connectsAndEnablesNotifications`.
    Expected: Test exits 0; helper transitions scan → connecting → discovering → connected and emits `connection.state` events.
    Evidence: .sisyphus/evidence/task-5-helper-connect.txt

  Scenario: Failure path Bluetooth powered off
    Tool: Bash
    Steps: Run `swift test --package-path electron/native/MightierBLEHelper --filter HelperBLEFailureTests/bluetoothPoweredOff`.
    Expected: Test exits 0; helper emits stable error code `BLE_POWERED_OFF`; no crash; no stdout logs outside protocol envelope.
    Evidence: .sisyphus/evidence/task-5-helper-bluetooth-off.txt
  ```

  **Commit**: YES | Message: `feat(helper): implement ble midi core` | Files: `electron/native/MightierBLEHelper/**`

- [x] 6. Implement Electron main helper supervisor and preload API

  **What to do**: Implement `electron/src/main/helperSupervisor.ts`, `electron/src/main/ipcHandlers.ts`, `electron/src/preload/index.ts`, and shared API types. Main process launches helper, validates protocol messages, handles request IDs/timeouts/cancellation, restarts helper after crash with bounded retries, maps helper errors to typed app errors, and owns BLE state. Preload exposes only capability methods/events like `window.mightier.scan.start()`, `scan.stop()`, `connect(deviceId)`, `disconnect()`, `parameters.commit(slotId, parameterId, value)`, `presets.*`, `qr.*`, and typed subscriptions. Add runtime validation on helper→main and renderer→main boundaries.
  **Must NOT do**: Do not expose raw `ipcRenderer`, raw helper messages, Node APIs, filesystem APIs, or process spawning to React.

  **Recommended Agent Profile**:
  - Category: `deep` - security and lifecycle-critical Electron main/preload work.
  - Skills: [`macos`] - process lifecycle and packaged helper path awareness.
  - Omitted: [`frontend-ui-ux`] - no visual UI work.

  **Parallelization**: Can Parallel: NO | Wave 2 | Blocks: tasks 9, 10, 11, 12, 13, 14 | Blocked By: tasks 2, 3, 5

  **References**:
  - External: https://www.electronjs.org/docs/latest/tutorial/context-isolation - preload isolation.
  - External: https://www.electronjs.org/docs/latest/tutorial/ipc - IPC guide.
  - External: https://www.electronjs.org/docs/latest/tutorial/security - security checklist.
  - Pattern: `Sources/MightierBLE/BLEState.swift` - state/error mapping.
  - Pattern: `MightierAmp/App/AppModel.swift` - app-level coordination responsibilities.

  **Acceptance Criteria**:
  - [ ] `npm --prefix electron run test:main` exits `0` and includes helper supervisor + preload contract tests.
  - [ ] Tests prove helper crash restart is bounded, unknown protocol version is rejected, malformed helper JSON is quarantined, and renderer receives typed safe errors.
  - [ ] E2E smoke verifies `window.mightier` exists and raw IPC/Node APIs do not.

  **QA Scenarios**:
  ```
  Scenario: Happy path renderer starts scan through typed bridge
    Tool: Playwright Electron
    Steps: Launch app with mocked helper; evaluate `window.mightier.scan.start()`; wait for mocked `scan.result` event.
    Expected: Main sends `scan.start` to helper; React receives typed device event; no raw helper JSON exposed.
    Evidence: .sisyphus/evidence/task-6-bridge-scan.json

  Scenario: Failure path helper crashes during scan
    Tool: Bash
    Steps: Run `npm --prefix electron test -- helperSupervisor.crash`.
    Expected: Supervisor emits user-safe `HELPER_CRASHED`, restarts up to configured max retries, and stops with `HELPER_RESTART_EXHAUSTED` after limit.
    Evidence: .sisyphus/evidence/task-6-helper-crash.txt
  ```

  **Commit**: YES | Message: `feat(electron): add helper supervisor and preload api` | Files: `electron/src/main/**`, `electron/src/preload/**`, `electron/src/shared/**`, `electron/tests/**`

- [x] 7. Port core Mighty Air domain, MIDI, and preset protocol logic to TypeScript

  **What to do**: Implement TypeScript modules under `electron/src/shared/domain/` and `electron/src/shared/midi/` for device profiles, identities, effect slots/definitions/parameters, preset envelopes, CC/SysEx/BLE MIDI packet formatting, binary preset parser/encoder, channel commands, save confirmation commands, preset chunk assembler, and QR prefix constants. Preserve Mighty Air constants and Flutter-compatible semantics. Tests must be fixture-first and compare against current Swift fixture expectations.
  **Must NOT do**: Do not bury protocol/domain logic inside React components. Do not change slot ordering, CC values, SysEx framing, or envelope casing.

  **Recommended Agent Profile**:
  - Category: `deep` - compatibility-critical porting.
  - Skills: [`Swift`] - map Swift behavior to TypeScript accurately.
  - Omitted: [`Bluetooth`] - BLE transport is helper task.

  **Parallelization**: Can Parallel: YES | Wave 2 | Blocks: tasks 8, 10, 13, 16 | Blocked By: task 4

  **References**:
  - Pattern: `Sources/MightierCore/MightyAirProfile.swift` - profile constants and QR prefix.
  - Pattern: `Sources/MightierCore/DeviceProfile.swift`, `DeviceIdentity.swift`, `EffectSlot.swift`, `EffectDefinition.swift`, `EffectParameter.swift` - domain model.
  - Pattern: `Sources/MightierCore/Preset.swift`, `PresetEnvelope.swift` - preset models.
  - Pattern: `Sources/MightierCore/MIDI/*.swift` - MIDI packet behavior.
  - Pattern: `Sources/MightierCore/Preset/*.swift` - preset protocol behavior.
  - Test: `Tests/MightierCoreTests/MightierCoreTests.swift` - golden behavior.

  **Acceptance Criteria**:
  - [ ] `npm --prefix electron test -- domain midi preset` exits `0`.
  - [ ] `npm --prefix electron run test:parity -- --core` exits `0` against migrated fixtures.
  - [ ] Tests verify BLE UUIDs, 7-slot chain order, CC formatting, SysEx formatting, binary preset parse/encode, channel selection, and save confirmation commands.

  **QA Scenarios**:
  ```
  Scenario: Happy path MIDI fixture parity
    Tool: Bash
    Steps: Run `npm --prefix electron run test:parity -- --core --fixture midi-cc-format`.
    Expected: TypeScript encoder output byte-for-byte matches Swift fixture.
    Evidence: .sisyphus/evidence/task-7-midi-parity.txt

  Scenario: Failure path unsupported slot/effect rejected
    Tool: Bash
    Steps: Run `npm --prefix electron test -- domain.unsupportedEffect`.
    Expected: Unsupported amp/effect fixture is rejected with stable validation error and no fallback mutation.
    Evidence: .sisyphus/evidence/task-7-unsupported-effect.txt
  ```

  **Commit**: YES | Message: `feat(core): port mighty air domain and midi protocol` | Files: `electron/src/shared/domain/**`, `electron/src/shared/midi/**`, `electron/tests/**`

- [x] 8. Port storage, import/export, and QR behavior to Electron services

  **What to do**: Implement services under `electron/src/main/storage/`, `electron/src/shared/storage/`, `electron/src/shared/qr/`, and preload-safe APIs. Preserve Application Support semantics with Electron `app.getPath('userData')` mapped to an app-specific `presets` directory; document coexistence with current Swift Application Support data. Implement local save/load/delete/search, import preview/import for single/multiple/Flutter library envelope, export single/multiple Flutter wrapper JSON, QR binary/base64 generation/decode, image import validation path, unknown-field preservation, corruption skipping, duplicate-name behavior, and user-selected file dialogs via main process only.
  **Must NOT do**: Do not let React access filesystem directly. Do not silently migrate/delete current Swift preset files. Do not alter Flutter-compatible wrapper keys.

  **Recommended Agent Profile**:
  - Category: `unspecified-high` - compatibility and filesystem edge cases.
  - Skills: [`macos`] - Application Support and file dialog behavior.
  - Omitted: [`Bluetooth`] - no BLE work.

  **Parallelization**: Can Parallel: NO | Wave 2 | Blocks: tasks 11, 12, 16 | Blocked By: tasks 1, 4, 7

  **References**:
  - Pattern: `Sources/MightierStorage/PresetFileManager.swift` - local storage paths/write behavior.
  - Pattern: `Sources/MightierStorage/PresetStorageService.swift` - load/save/delete and corruption handling.
  - Pattern: `Sources/MightierStorage/PresetImportService.swift` - import preview behavior.
  - Pattern: `Sources/MightierStorage/PresetExportService.swift` - Flutter-compatible export.
  - Pattern: `Sources/MightierQR/QRGenerator.swift`, `QRDecoder.swift`, `QRValidation.swift`, `QRImageImporter.swift` - QR behavior.
  - Test: `Tests/MightierStorageTests/MightierStorageTests.swift`, `Tests/MightierQRTests/MightierQRTests.swift` - behavior spec.

  **Acceptance Criteria**:
  - [ ] `npm --prefix electron test -- storage qr` exits `0`.
  - [ ] `npm --prefix electron run test:parity -- --storage --qr` exits `0`.
  - [ ] Tests cover missing storage directory, read-only/unavailable directory, corrupt file skip, duplicate names, unknown fields, QR invalid prefix, QR invalid base64, and image import failure.

  **QA Scenarios**:
  ```
  Scenario: Happy path Flutter export round-trip
    Tool: Bash
    Steps: Run `npm --prefix electron run test:parity -- --fixture flutter-export-roundtrip`.
    Expected: Electron imports Swift-compatible preset JSON and exports semantically equivalent Flutter wrapper JSON with unknown fields preserved.
    Evidence: .sisyphus/evidence/task-8-export-roundtrip.txt

  Scenario: Failure path storage read-only
    Tool: Bash
    Steps: Run `npm --prefix electron test -- storage.readOnlyDirectory`.
    Expected: Save fails with user-safe `STORAGE_WRITE_FAILED`; existing files are not deleted or corrupted.
    Evidence: .sisyphus/evidence/task-8-storage-readonly.txt
  ```

  **Commit**: YES | Message: `feat(electron): port storage and qr services` | Files: `electron/src/main/storage/**`, `electron/src/shared/storage/**`, `electron/src/shared/qr/**`, `electron/tests/**`

- [x] 9. Implement React app shell and state model

  **What to do**: Implement the renderer shell under `electron/src/renderer/` with React + TypeScript. Mirror current `NavigationSplitView` structure: sidebar for connection/device/local presets and detail area for connected editor/empty states. Create renderer state stores/hooks that subscribe to preload bridge events but do not own authoritative BLE state. Include app-level error/status surfaces, menu-triggered actions routed through preload, and accessibility labels/test IDs for all major controls.
  **Must NOT do**: Do not introduce visual redesign, new navigation, remote content, renderer filesystem access, or renderer BLE state authority.

  **Recommended Agent Profile**:
  - Category: `visual-engineering` - UI shell parity and interaction polish.
  - Skills: [`frontend-ui-ux`, `uncodixfy`] - avoid generic AI UI while preserving current UX.
  - Omitted: [`Bluetooth`] - use mocked/preload events only.

  **Parallelization**: Can Parallel: NO | Wave 3 | Blocks: tasks 10, 11, 12 | Blocked By: tasks 1, 2, 6

  **References**:
  - Pattern: `MightierAmp/Views/ContentView.swift` - current split layout.
  - Pattern: `MightierAmp/Views/SupportViews.swift` - empty/error/permission states.
  - Pattern: `MightierAmp/MightierAmpApp.swift` - menu/status app composition.
  - API/Type: `electron/src/preload/index.ts` - typed bridge from task 6.

  **Acceptance Criteria**:
  - [ ] `npm --prefix electron test -- renderer.shell` exits `0`.
  - [ ] `npm --prefix electron run test:e2e -- --grep "app shell"` exits `0`.
  - [ ] Renderer security test still proves no direct Node/Electron/helper access.

  **QA Scenarios**:
  ```
  Scenario: Happy path shell renders disconnected state
    Tool: Playwright Electron
    Steps: Launch app with mocked helper disconnected; query `[data-testid="connection-status"]`, `[data-testid="device-list"]`, `[data-testid="preset-sidebar"]`, `[data-testid="editor-empty-state"]`.
    Expected: All selectors are visible; Scan action is enabled; detail area shows disconnected/empty state.
    Evidence: .sisyphus/evidence/task-9-shell-disconnected.png

  Scenario: Failure path main/preload error is displayed safely
    Tool: Playwright Electron
    Steps: Mock preload event `HELPER_NOT_FOUND`; inspect `[data-testid="app-error"]`.
    Expected: User-safe error appears; no stack trace, raw JSON, filesystem path leak, or helper stderr dump appears in React UI.
    Evidence: .sisyphus/evidence/task-9-error-safe.png
  ```

  **Commit**: YES | Message: `feat(renderer): add parity app shell` | Files: `electron/src/renderer/**`, `electron/tests/e2e/**`

- [x] 10. Implement connection, channel, effects chain, and parameter editor UI

  **What to do**: Implement React components matching current connection and editor workflows: connection status banner, scan/stop/disconnect buttons, device list with RSSI/connect actions, connected detail, channel selector A/B/C/D, 7-slot effects chain, effect enable/type switching where current Swift supports it, parameter sliders with drag-end commit, and save confirmation. Use domain types from task 7 and bridge APIs from task 6. Parameter commits must call the typed preload API and produce helper `parameter.commit` messages through main.
  **Must NOT do**: Do not repeat the Swift composition gap where editor commits are disconnected from MIDI. Do not send raw MIDI bytes directly from React.

  **Recommended Agent Profile**:
  - Category: `visual-engineering` - React UI with interaction parity.
  - Skills: [`frontend-ui-ux`, `Bluetooth`] - UI state must reflect BLE behavior.
  - Omitted: [`swiftui-expert-skill`] - not editing SwiftUI.

  **Parallelization**: Can Parallel: NO | Wave 3 | Blocks: tasks 13, 16 | Blocked By: tasks 1, 2, 6, 7, 9

  **References**:
  - Pattern: `MightierAmp/Views/ConnectionStatusView.swift` - connection actions/states.
  - Pattern: `MightierAmp/Views/DeviceListView.swift` - scan results.
  - Pattern: `MightierAmp/Views/EffectsChainView.swift`, `EffectSlotView.swift` - effects chain layout.
  - Pattern: `MightierAmp/Views/ParameterEditorView.swift` - slider/commit behavior.
  - Pattern: `MightierAmp/Views/ChannelSelectorView.swift`, `SaveConfirmationView.swift` - channel/save workflows.
  - Pattern: `MightierAmp/ViewModels/EffectsChainViewModel.swift` - editor behavior.
  - Known gap: `MightierAmp/App/AppModel.swift` creates `EffectsChainViewModel(..., midiManager: nil)` - Electron must wire live commit path.

  **Acceptance Criteria**:
  - [ ] `npm --prefix electron test -- renderer.editor` exits `0`.
  - [ ] `npm --prefix electron run test:e2e -- --grep "connection editor"` exits `0`.
  - [ ] E2E proves slider drag-end triggers exactly one validated `parameter.commit` helper command with slot/parameter/value.

  **QA Scenarios**:
  ```
  Scenario: Happy path connect and edit parameter
    Tool: Playwright Electron
    Steps: Launch with mocked helper; click `[data-testid="scan-button"]`; click `[data-testid="connect-device-Mighty-Air"]`; drag `[data-testid="parameter-gain-slider"]` to value 42; release mouse.
    Expected: UI shows connected Mighty Air, 7 slots visible, and mocked helper log records one `parameter.commit` command for gain value 42 after release.
    Evidence: .sisyphus/evidence/task-10-edit-parameter.json

  Scenario: Failure path disconnect during parameter edit
    Tool: Playwright Electron
    Steps: Start slider drag; emit helper `connection.state=disconnected`; release slider.
    Expected: UI disables commit, shows disconnected state, and no stale `parameter.commit` is sent after disconnect.
    Evidence: .sisyphus/evidence/task-10-disconnect-during-edit.json
  ```

  **Commit**: YES | Message: `feat(renderer): implement connection and editor parity` | Files: `electron/src/renderer/**`, `electron/tests/**`

- [x] 11. Implement preset sidebar, library, import, and export UI

  **What to do**: Implement React preset library workflows matching current sidebar: local preset list, search/filter, save current preset, delete preset with confirmation if needed, import preview sheet, import single/multiple/Flutter library envelope, export single/multiple via main-process dialogs, status/error messages, active preset selection, and empty states. Use storage APIs from task 8 and domain types from task 7.
  **Must NOT do**: Do not access filesystem from renderer. Do not silently overwrite/delete presets without the current Swift-equivalent confirmation/error behavior.

  **Recommended Agent Profile**:
  - Category: `visual-engineering` - UI workflow parity.
  - Skills: [`frontend-ui-ux`, `macos`] - native file dialog and macOS UX expectations.
  - Omitted: [`Bluetooth`] - storage UI uses mocked/current preset state.

  **Parallelization**: Can Parallel: NO | Wave 3 | Blocks: task 16 | Blocked By: tasks 1, 2, 6, 8, 9

  **References**:
  - Pattern: `MightierAmp/Views/PresetSidebarView.swift` - sidebar workflows.
  - Pattern: `MightierAmp/Views/PresetSearchBar.swift`, `PresetListItemView.swift` - subcomponent behavior.
  - Pattern: `MightierAmp/ViewModels/PresetSidebarViewModel.swift` - behavior/state model.
  - Pattern: `Sources/MightierStorage/PresetFileDialogAdapter.swift` - native dialog boundary.
  - Test: `Tests/MightierAmpTests/PresetSidebarViewModelTests.swift` - app-level preset behavior.

  **Acceptance Criteria**:
  - [ ] `npm --prefix electron test -- renderer.presets` exits `0`.
  - [ ] `npm --prefix electron run test:e2e -- --grep "preset sidebar"` exits `0`.
  - [ ] Import/export e2e uses fixture files and verifies user-visible preview/status text and generated export content.

  **QA Scenarios**:
  ```
  Scenario: Happy path import preview and save
    Tool: Playwright Electron
    Steps: Launch app; trigger `[data-testid="import-preset-button"]`; choose `electron/fixtures/parity/storage/flutter-library-valid.json`; confirm `[data-testid="import-confirm-button"]`.
    Expected: Preview lists expected preset count/names; after confirm, presets appear in `[data-testid="preset-list"]` and success status appears.
    Evidence: .sisyphus/evidence/task-11-import-preview.png

  Scenario: Failure path corrupt import file
    Tool: Playwright Electron
    Steps: Trigger import with `electron/fixtures/parity/storage/corrupt-preset.json`.
    Expected: Preview is rejected with user-safe validation error; local preset list remains unchanged.
    Evidence: .sisyphus/evidence/task-11-corrupt-import.png
  ```

  **Commit**: YES | Message: `feat(renderer): implement preset library parity` | Files: `electron/src/renderer/**`, `electron/tests/**`

- [x] 12. Implement QR share, scan, and image import UI

  **What to do**: Implement QR workflows matching current Swift UI: QR share sheet for selected/current preset, QR scan sheet, camera permission/error states, image import fallback, QR validation errors, and imported preset preview handoff to storage flow. Use `qrcode` for QR generation and `jsqr` for QR decode/image scanning; failing parity fixtures are blockers, not permission to switch libraries without updating this plan. Camera scanning uses renderer `navigator.mediaDevices.getUserMedia` gated by Electron main `session.setPermissionRequestHandler`; file image import uses main-process file dialog and shared QR decoder.
  **Must NOT do**: Do not treat QR as optional; strict parity requires QR generate/decode/image import coverage. Do not bypass validation before import.

  **Recommended Agent Profile**:
  - Category: `visual-engineering` - camera/QR UI and error states.
  - Skills: [`macos`, `frontend-ui-ux`] - camera permissions and native file import.
  - Omitted: [`Bluetooth`] - QR is data workflow.

  **Parallelization**: Can Parallel: NO | Wave 3 | Blocks: task 16 | Blocked By: tasks 1, 2, 6, 8, 9

  **References**:
  - Pattern: `MightierAmp/Views/QRCodeViews.swift` - QR sheets and camera/image import flow.
  - Pattern: `Sources/MightierQR/QRGenerator.swift`, `QRDecoder.swift`, `QRValidation.swift`, `QRCameraSession.swift`, `QRImageImporter.swift` - QR behavior.
  - Pattern: `MightierAmp/Resources/Info.plist` - camera/Bluetooth permission strings.
  - Test: `Tests/MightierQRTests/MightierQRTests.swift` - QR spec.

  **Acceptance Criteria**:
  - [ ] `npm --prefix electron test -- renderer.qr qr` exits `0`.
  - [ ] `npm --prefix electron run test:e2e -- --grep "qr"` exits `0` with mocked camera/image fixtures.
  - [ ] QR generated from parity fixture decodes back to equivalent preset; invalid QR/image shows safe error.

  **QA Scenarios**:
  ```
  Scenario: Happy path QR share decodes round-trip
    Tool: Playwright Electron
    Steps: Select fixture preset; click `[data-testid="share-qr-button"]`; capture displayed QR payload via test hook; run decoder against payload.
    Expected: Decoded preset matches selected preset identity/effects/parameters and QR prefix is `nux://MightyAmp:`.
    Evidence: .sisyphus/evidence/task-12-qr-roundtrip.json

  Scenario: Failure path invalid QR image import
    Tool: Playwright Electron
    Steps: Click `[data-testid="import-qr-image-button"]`; choose `electron/fixtures/parity/qr/not-a-qr.png`.
    Expected: User-safe invalid QR/image message appears; no preset is imported.
    Evidence: .sisyphus/evidence/task-12-invalid-qr-image.png
  ```

  **Commit**: YES | Message: `feat(renderer): implement qr workflow parity` | Files: `electron/src/renderer/**`, `electron/src/shared/qr/**`, `electron/tests/**`

- [ ] 13. Wire live MIDI integration end-to-end with mocked helper

  **What to do**: Connect React editor actions through preload, main supervisor, helper protocol, helper MIDI write queue, and mocked BLE characteristic. Prove parameter commits, channel select, save confirmation, preset read/write where supported, reconnect behavior, write queue ordering/pacing, and error propagation. This task explicitly closes the current Swift composition gap by making live MIDI sends mandatory and tested.
  **Must NOT do**: Do not allow UI-only state changes to masquerade as amp control. Do not bypass the helper protocol with ad hoc IPC or raw byte writes from React.

  **Recommended Agent Profile**:
  - Category: `deep` - end-to-end integration across UI/main/helper/BLE mocks.
  - Skills: [`Bluetooth`, `Swift`, `swift-development`] - MIDI and helper validation.
  - Omitted: [`frontend-ui-ux`] - UI components already exist; this is integration.

  **Parallelization**: Can Parallel: NO | Wave 4 | Blocks: tasks 14, 16 | Blocked By: tasks 3, 5, 6, 7, 10

  **References**:
  - Pattern: `MightierAmp/ViewModels/ParameterControlViewModel.swift` - commit-on-drag-end behavior.
  - Pattern: `Sources/MightierBLE/MIDIManager.swift` - CC/SysEx write behavior.
  - Pattern: `Sources/MightierBLE/MIDIWriteQueue.swift` - pacing/ordering.
  - Known gap: `MightierAmp/App/AppModel.swift` - `midiManager: nil` must not recur.
  - Test: `Tests/MightierBLETests/MightierBLETests.swift` - queue and write support tests.

  **Acceptance Criteria**:
  - [ ] `npm --prefix electron run test:e2e -- --grep "live midi"` exits `0` with mocked helper/BLE.
  - [ ] `swift test --package-path electron/native/MightierBLEHelper --filter MIDIWriteQueueTests` exits `0`.
  - [ ] Integration evidence shows parameter commit → helper command → queued BLE write in order and with configured spacing.

  **QA Scenarios**:
  ```
  Scenario: Happy path parameter edit writes BLE MIDI
    Tool: Playwright Electron + Bash
    Steps: Launch mocked helper/BLE; connect Mighty Air; change amp gain slider; inspect helper mock BLE write log.
    Expected: One `parameter.commit` becomes expected CC/BLE MIDI packet; packet is queued and written after drag release with no duplicate writes.
    Evidence: .sisyphus/evidence/task-13-live-midi-write.json

  Scenario: Failure path write queue saturation
    Tool: Bash
    Steps: Run `npm --prefix electron run test:e2e -- --grep "write queue saturation"`.
    Expected: Saturation returns stable retryable error or backpressure state; UI shows safe message; command ordering remains intact.
    Evidence: .sisyphus/evidence/task-13-queue-saturation.txt
  ```

  **Commit**: YES | Message: `feat(electron): wire live midi control path` | Files: `electron/src/**`, `electron/native/MightierBLEHelper/**`, `electron/tests/**`

- [ ] 14. Add environment-gated Mighty Air hardware QA runner

  **What to do**: Add `electron/tests/hardware/` runner invoked by `MIGHTIER_HARDWARE_QA=1 npm --prefix electron run test:hardware`. It must launch Electron main with the development helper path `electron/native/MightierBLEHelper/.build/debug/MightierBLEHelper` and execute scan, connect, profile detection, parameter write, channel select, disconnect/reconnect, and QR/storage non-hardware checks. If required env/device is absent, output machine-readable skip evidence (`SKIPPED_HARDWARE_QA`) with reason and exit code `0`; if env is set but device/check fails, exit non-zero. Store evidence under `.sisyphus/evidence/task-14-hardware-qa.*`.
  **Must NOT do**: Do not make normal CI require physical hardware. Do not silently pass hardware tests when env is set and device is missing.

  **Recommended Agent Profile**:
  - Category: `unspecified-high` - hardware-gated QA harness and failure semantics.
  - Skills: [`Bluetooth`, `macos`] - BLE hardware and macOS permissions.
  - Omitted: [`frontend-ui-ux`] - mostly test harness.

  **Parallelization**: Can Parallel: NO | Wave 4 | Blocks: task 17 | Blocked By: tasks 3, 5, 6, 13

  **References**:
  - Pattern: `.sisyphus/evidence/f3-hardware-qa/blocked-by-hardware.md` - current hardware QA checklist/blocker format.
  - Pattern: `Sources/MightierBLE/DeviceDetectionService.swift` - detection handshakes.
  - Pattern: `Sources/MightierCore/MightyAirProfile.swift` - Mighty Air UUID/profile constants.

  **Acceptance Criteria**:
  - [ ] `npm --prefix electron run test:hardware` exits `0` without env and writes explicit skip evidence.
  - [ ] With `MIGHTIER_HARDWARE_QA=1` and configured Mighty Air hardware, the command runs real scan/connect/write/disconnect scenarios and exits `0` only on pass.
  - [ ] With env set but no device, the command exits non-zero and records missing-device failure.

  **QA Scenarios**:
  ```
  Scenario: Happy path hardware unavailable skip
    Tool: Bash
    Steps: Run `npm --prefix electron run test:hardware` without `MIGHTIER_HARDWARE_QA`.
    Expected: Exit 0; evidence JSON contains `status: "SKIPPED_HARDWARE_QA"` and reason `env_not_enabled`.
    Evidence: .sisyphus/evidence/task-14-hardware-skip.json

  Scenario: Failure path env set but Mighty Air missing
    Tool: Bash
    Steps: Run `MIGHTIER_HARDWARE_QA=1 MIGHTIER_EXPECT_DEVICE=Mighty-Air npm --prefix electron run test:hardware` in an environment without the device.
    Expected: Exit non-zero; evidence contains `status: "FAILED"`, `code: "HARDWARE_DEVICE_NOT_FOUND"`.
    Evidence: .sisyphus/evidence/task-14-hardware-missing.json
  ```

  **Commit**: YES | Message: `test(electron): add hardware qa runner` | Files: `electron/tests/hardware/**`, `electron/package.json`

- [ ] 15. Implement macOS packaging, helper embedding, signing, and notarization path

  **What to do**: Configure Electron Forge macOS package/make to embed the Swift helper in the app bundle resources path `Contents/Resources/MightierBLEHelper`, rebuild/build helper for release, sign all nested binaries in signed release mode, set hardened runtime, enable app sandbox entitlements matching current Swift app needs, include `NSBluetoothAlwaysUsageDescription`, camera permission string, user-selected file access, and `com.apple.security.device.bluetooth`. Add `package:mac` for unsigned/dev local packaging and `package:mac:signed` for env/keychain-backed Developer ID signing/notarization. Validate packaged app can locate helper using packaged path and development path.
  **Must NOT do**: Do not commit certificates, Apple IDs, app-specific passwords, API keys, or keychain profile secrets. Do not ship unsigned helper inside signed app.

  **Recommended Agent Profile**:
  - Category: `unspecified-high` - macOS packaging/signing has many edge cases.
  - Skills: [`macos`, `swift-development`] - Xcode/Swift binary and notarization context.
  - Omitted: [`frontend-ui-ux`] - no UI work.

  **Parallelization**: Can Parallel: NO | Wave 4 | Blocks: task 17 | Blocked By: tasks 2, 5

  **References**:
  - Pattern: `MightierAmp/Resources/Info.plist` - current Bluetooth/camera permission strings.
  - Pattern: `MightierAmp/Resources/MightierAmp.entitlements` - sandbox/Bluetooth/camera/file entitlements.
  - External: https://www.electronjs.org/docs/latest/tutorial/code-signing - Electron code signing.
  - External: https://www.electronforge.io/guides/code-signing/code-signing-macos.md - Forge macOS signing.
  - External: https://github.com/electron/notarize - notarization tooling.
  - External: https://developer.apple.com/documentation/bundleresources/information_property_list/nsbluetoothalwaysusagedescription - Bluetooth usage string.
  - External: https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.security.device.bluetooth - Bluetooth entitlement.

  **Acceptance Criteria**:
  - [ ] `npm --prefix electron run package:mac` exits `0` on local unsigned/dev configuration and includes helper binary in bundle.
  - [ ] Packaged app helper resolution test exits `0`.
  - [ ] Signing/notarization docs use env/keychain placeholders only and contain no secrets.
  - [ ] `npm --prefix electron run package:mac:signed` exits `0` when signing/notarization env is configured; without env, it exits `0` with explicit `SKIPPED_SIGNED_PACKAGE` evidence and does not pretend to notarize.

  **QA Scenarios**:
  ```
  Scenario: Happy path package contains helper
    Tool: Bash
    Steps: Run `npm --prefix electron run package:mac`; inspect generated `.app` for `MightierBLEHelper`; run helper resolution test.
    Expected: App bundle exists; helper binary exists; main process can resolve helper path in packaged mode.
    Evidence: .sisyphus/evidence/task-15-package-helper.txt

  Scenario: Failure path secrets are not committed
    Tool: Bash
    Steps: Run repository secret scan or `grep -R -E "APPLE_ID|APP_SPECIFIC|BEGIN CERTIFICATE|notarize.*password" electron`.
    Expected: Only placeholder/env-var documentation appears; no credential values or certificate material.
    Evidence: .sisyphus/evidence/task-15-no-secrets.txt
  ```

  **Commit**: YES | Message: `build(electron): package mac app with helper` | Files: `electron/forge.config.ts`, `electron/package.json`, `electron/native/**`, `electron/docs/**`

- [ ] 16. Add CI-style automation gates and parity report generation

  **What to do**: Add local CI-style scripts that run all non-hardware gates in deterministic order: existing Swift build/test, helper build/test, Electron unit/protocol/parity/e2e/build/package. Add `npm --prefix electron run verify:all` and generate `electron/reports/parity-report.json` summarizing the task-1 parity matrix with pass/fail/skip status. Do not add remote CI workflow files in this plan; leave GitHub Actions or other hosted CI as a separate future decision. Hardware QA must be listed separately and skipped unless env-enabled.
  **Must NOT do**: Do not require Apple signing credentials or hardware in PR/default CI. Do not mark hardware skip as hardware pass.

  **Recommended Agent Profile**:
  - Category: `unspecified-high` - automation and reporting across Swift/Electron/helper.
  - Skills: [`swift-development`, `macos`] - build/test command correctness.
  - Omitted: [`frontend-ui-ux`] - no UI changes except e2e.

  **Parallelization**: Can Parallel: NO | Wave 5 | Blocks: task 17 | Blocked By: tasks 1, 2, 4, 7, 8, 10, 11, 12, 13

  **References**:
  - Pattern: `AGENTS.md` - documented Swift build/test commands.
  - Pattern: `Package.swift` - Swift package targets.
  - Pattern: `MightierAmp.xcodeproj/xcshareddata/xcschemes/MightierAmp.xcscheme` - Xcode app scheme.
  - Pattern: `electron/docs/parity-matrix.md` - pass/fail report source.

  **Acceptance Criteria**:
  - [ ] `npm --prefix electron run verify:all` exits `0` in non-hardware environment.
  - [ ] Verify output includes explicit statuses for Swift tests, helper tests, Electron tests, protocol tests, parity tests, e2e tests, build, package, and hardware skip.
  - [ ] `electron/reports/parity-report.json` validates against a schema and has no unchecked required parity rows except documented hardware-gated rows.

  **QA Scenarios**:
  ```
  Scenario: Happy path non-hardware verify all
    Tool: Bash
    Steps: Run `npm --prefix electron run verify:all`.
    Expected: Exit 0; all deterministic gates pass; hardware row is `SKIPPED_HARDWARE_QA` not `PASS`.
    Evidence: .sisyphus/evidence/task-16-verify-all.txt

  Scenario: Failure path parity row missing acceptance evidence
    Tool: Bash
    Steps: Temporarily run report validation against a fixture with one missing required row status.
    Expected: Validator exits non-zero with stable code `PARITY_ROW_INCOMPLETE`.
    Evidence: .sisyphus/evidence/task-16-parity-report-failure.txt
  ```

  **Commit**: YES | Message: `ci(electron): add rewrite verification gates` | Files: `electron/package.json`, `electron/scripts/**`, `electron/reports/**`

- [ ] 17. Document side-by-side cutover and Swift app replacement criteria

  **What to do**: Create `electron/docs/cutover.md` that states Swift app remains source-of-truth until user approval after final verification. Define exact release gate: parity matrix complete, all deterministic gates pass, packaging/helper signing path passes, hardware QA pass or explicit accepted skip, no critical security findings, no data compatibility failures, and user explicitly says okay after final verification. Include rollback/coexistence notes for Application Support preset data and exported files. Do not remove Swift source in this plan.
  **Must NOT do**: Do not delete, archive, or stop building the Swift app. Do not imply Electron replaces Swift before final approval.

  **Recommended Agent Profile**:
  - Category: `writing` - release/cutover documentation.
  - Skills: [`macos`] - app distribution and user data location context.
  - Omitted: [`Bluetooth`] - no BLE implementation.

  **Parallelization**: Can Parallel: NO | Wave 5 | Blocks: F1-F4 | Blocked By: tasks 1, 14, 15, 16

  **References**:
  - Pattern: `.sisyphus/plans/mightier-amp-macos-v1.md` - existing app plan and hardware QA policy.
  - Pattern: `.sisyphus/evidence/f3-hardware-qa/blocked-by-hardware.md` - current hardware blocker precedent.
  - Pattern: `Sources/MightierStorage/PresetFileManager.swift` - Swift local data location semantics.
  - Pattern: `electron/reports/parity-report.json` - generated gate status.

  **Acceptance Criteria**:
  - [ ] `test -f electron/docs/cutover.md` exits `0`.
  - [ ] `grep -E "Swift app remains|user approval|Do not remove|rollback|Application Support|hardware" electron/docs/cutover.md` returns all required concepts.
  - [ ] Cutover doc references `electron/reports/parity-report.json` and final verification approval requirement.

  **QA Scenarios**:
  ```
  Scenario: Happy path cutover gate is explicit
    Tool: Bash
    Steps: Run grep checks for all required gate terms in `electron/docs/cutover.md`.
    Expected: Document states Electron can replace Swift only after parity/report/security/packaging/hardware gates and explicit user okay.
    Evidence: .sisyphus/evidence/task-17-cutover-gates.txt

  Scenario: Failure path no Swift removal instruction
    Tool: Bash
    Steps: Run `grep -E "rm -rf MightierAmp|delete Swift|remove Sources|archive Swift" electron/docs/cutover.md`.
    Expected: No destructive command/instruction appears; if terms appear, they are in prohibited-action context only.
    Evidence: .sisyphus/evidence/task-17-no-swift-removal.txt
  ```

  **Commit**: YES | Message: `docs(electron): define side-by-side cutover gates` | Files: `electron/docs/cutover.md`

## Final Verification Wave (MANDATORY — after ALL implementation tasks)
> 4 review agents run in PARALLEL. ALL must APPROVE. Present consolidated results to user and get explicit "okay" before completing.
> **Do NOT auto-proceed after verification. Wait for user's explicit approval before marking work complete.**
> **Never mark F1-F4 as checked before getting user's okay.** Rejection or user feedback -> fix -> re-run -> present again -> wait for okay.
- [ ] F1. Plan Compliance Audit — oracle
- [ ] F2. Code Quality Review — unspecified-high
- [ ] F3. Real Manual QA — unspecified-high (+ playwright if UI)
- [ ] F4. Scope Fidelity Check — deep

## Commit Strategy
- Commit per task when acceptance criteria pass.
- Use conventional commit messages specified per task.
- Do not commit secrets, Apple credentials, certificates, provisioning profiles, `.env`, generated evidence videos larger than repo policy allows, or local hardware identifiers.
- Do not remove Swift app source in this plan; cutover task only records approval criteria.

## Success Criteria
- Electron app has strict parity with current Swift app workflows, fixtures, and BLE behavior.
- Swift helper protocol and Electron preload API are versioned, typed, validated, and covered by tests.
- Renderer has secure Electron defaults and cannot directly access Node/Electron/BLE/filesystem.
- Existing Swift tests and new Electron/helper tests pass.
- Packaged macOS app includes signed helper and declares required Bluetooth/camera/user-selected-file permissions.
- Hardware QA either passes with Mighty Air or records explicit environment-gated skip evidence.
