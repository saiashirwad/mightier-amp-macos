# Learnings: Parity Matrix and Scope Guardrails

- The existing Swift implementation uses a NavigationSplitView architecture with a 250-400pt sidebar and 500-600pt detail view. This should be preserved in the Electron/React rewrite for visual parity.
- Bluetooth state management in the Swift app handles unauthorized, unsupported, poweredOff, and resetting states explicitly. The Electron app must mirror these state transitions.
- The 7-slot Mighty Air chain is strictly enforced: Gate -> EFX -> Amp -> Cabinet -> Modulation -> Delay -> Reverb. 
- Real-time parameter updates are rate-limited to 10ms and only sent on slider release (not on every tick), which is a critical performance detail for the MIDI queue.
- Preset storage uses UUIDs for filenames but preserves display names and categories in a JSON envelope.
- QR payloads use the `nux://MightyAmp:` prefix with base64 encoded JSON/binary data.

## 2026-05-03 - Helper JSON-lines protocol
- Electron helper protocol starts at version 1.0.0 and uses one UTF-8 JSON object per stdout line; stderr remains reserved for logs and diagnostics.
- Renderer-to-helper writes are domain commands only (`parameter.commit`, `channel.select`, preset operations); raw MIDI byte writes are intentionally invalid.
- Required protocol fixtures live in `electron/fixtures/protocol/` and are covered by `npm --prefix electron run test:protocol`.
- Electron Forge may need `npm_config_user_agent` set in this environment because its package-manager preflight otherwise sees npm version as undefined.

## 2026-05-03 - Secure Electron scaffold

- Electron Forge Webpack + TypeScript works under `electron/` with React renderer, strict TypeScript, Vitest/RTL unit tests, and Playwright config.
- npm 11.12.1 exposed `npm_config_user_agent` as `npm/undefined` to Electron Forge in this environment; setting `npm_config_user_agent=npm/11.12.1` in Forge package scripts lets the Forge system check pass reproducibly.
- Static security tests in `electron/tests/unit/main/security.test.ts` assert `nodeIntegration: false`, `contextIsolation: true`, `sandbox: true`, blocked navigation/new-window handling, and restrictive CSP strings.

## 2026-05-03 - Electron parity fixtures

- Migrated the eight Swift `Tests/Fixtures/FlutterCompatibility/*.json` files into `electron/fixtures/parity/` as byte-for-byte root copies and organized Electron-domain copies under `ble/`, `midi/`, `slots/`, `presets/`, `storage/`, and `qr/`.
- Preserved Flutter compatibility-sensitive JSON casing and keys (`Version`, `Categories`, `product_id`, `fx_type`, `inactiveEffects`) in parity fixtures; tests compare organized fixture JSON semantics against the Swift source fixtures.
- Added edge fixtures for invalid parser input, corrupt loader input, unknown future fields, missing optional fields, duplicate preset names, unsupported product/effect values, Flutter library envelope import, export round trips, and QR image import cases.
- `npm --prefix electron run test:parity -- --fixtures-only` is supported through the Vitest wrapper by filtering the fixture-only marker before invoking Vitest.

## 2026-05-03 - Swift BLE helper tests

- `electron/native/MightierBLEHelper` can test the executable target directly with Swift Testing via `@testable import MightierBLEHelper`; the required command is `swift test --package-path electron/native/MightierBLEHelper -Xswiftc -warnings-as-errors`.
- Helper BLE tests use fake `CentralManaging`, `PeripheralRepresenting`, `ServiceRepresenting`, `CharacteristicRepresenting`, `BLEScheduler`, and `MIDIWriteClock` seams, so scan/connect/failure/write-queue coverage requires no real Bluetooth hardware.
- The helper connection handshake enqueues four critical SysEx operations after notifications enable; tests that assert queue saturation should account for those pending detection writes.
- SourceKit may report `No such module 'Testing'` for one helper test file in this nested package even when SwiftPM builds and runs all Swift Testing tests successfully.

## Electron helper supervisor and preload boundary - 2026-05-03
- Main helper supervision now wraps the Swift BLE helper JSON-lines protocol with request ID tracking, timeout cancellation, typed helper event forwarding, BLE state ownership, and bounded crash restart attempts.
- Renderer access should stay capability-based through `window.mightier`; preload invokes named IPC channels and never exposes raw `ipcRenderer`, Node APIs, helper messages, or process spawning.
- Runtime validation happens at both boundaries: renderer commands are converted into protocol-shaped requests and checked with `validateProtocolMessage`; helper stdout is parsed with `parseProtocolLine` before responses/events are accepted.
- With `exactOptionalPropertyTypes`, omit optional protocol payload fields instead of assigning `undefined`; supervisor-owned mutable state uses explicit `T | undefined` when fields need clearing.

## 2026-05-03 - TypeScript MightyCore domain and MIDI port
- Mighty Air domain constants now live under `electron/src/shared/domain/`: BLE MIDI UUIDs, QR prefix/device IDs, vendor/product IDs, channel-change CC 49, and the exact 7-slot chain Gate -> EFX -> Amp -> Cabinet -> Modulation -> Delay -> Reverb.
- Preset JSON conversion keeps Swift/Flutter boundary casing (`product_id`, `fx_type`, `inactiveEffects`, `Version`, `Categories`) while TypeScript domain objects use `productID`, `fxType`, and keyed effect maps.
- MIDI packet helpers mirror Swift byte framing: CC `[128,128,176,control,value]`, SysEx vendor/product little-endian framing, and BLE packet wrappers that pass bytes through unchanged.
- Preset binary parser/encoder uses the Swift Mighty Plug/Air 34-byte index map; enabled flags encode as `0`/`1`, so parsed nonzero enabled payload bytes normalize on encode just like Swift.
- `npm --prefix electron run test:parity -- --core` requires `tests/run-vitest.cjs` to filter `--core` as an orchestration-only flag before invoking Vitest.
- Keep Swift parity surfaces visible in TS even when JS would normally use simpler primitives: `EffectParameter.range`, structured `ValidationError`/`MIDIMessageError`/`PresetProtocolError`, Plug/Air preset index ranges, and preset export wrapper helpers prevent future code from guessing protocol semantics.

## 2026-05-03 - Electron storage and QR services
- Electron local preset storage maps Application Support semantics to `path.join(app.getPath('userData'), 'presets')`, stores one UUID-named JSON envelope per preset, skips corrupt/non-UUID files during load, and preserves unknown top-level envelope fields when overwriting.
- Import parity needs to accept all current fixture shapes: `preset-single`, `preset-multiple`, Flutter `Version`/`Categories`, and the Electron versioned `{ version, createdAt, presets }` library export wrapper. Missing `product_id` falls back to `mighty_plug_air` before validation.
- Duplicate imported preset names preserve `preset.name` for Flutter parity while local storage disambiguates `displayName` as `Name`, `Name (2)`, etc.
- QR binary parity uses the `nux://MightyAmp:` prefix with a 42-byte Flutter frame: 2-byte device/firmware header plus a 40-byte preset body. The existing Electron MIDI parser consumes the first 34 preset bytes, so QR generation pads the frame and QR decoding trims to parser length.
- Renderer storage/QR access stays preload-safe: filesystem reads/writes and open/save/image dialogs are only in main-process IPC handlers and storage services.
- Storage IDs crossing IPC must be UUID-only and defensively resolved under the presets directory before write/delete; path-like IDs such as `../outside` are rejected before filesystem access.
- Renderer-returned import previews are untrusted. Revalidate format, preset count, product ID, and preset structure immediately before insertion, even if the preview originally came from a main-process dialog.
- QR image import should decode actual PNG/JPEG pixels in main/shared QR code, not scan image bytes for embedded text. `jsqr` with PNG/JPEG decoding covers the current Electron test path and keeps image import behavior honest.

## Presets Library Implementation
- Successfully implemented the PresetSidebar components using existing `window.mightier.storage` API methods.
- Using `PresetImportPreview` type for the intermediate import state.
- Components were kept minimal and modular following the React patterns established in `ConnectionStatus.tsx` and `EffectsChain.tsx`.
- Modals/sheets render nicely above the workspace.
- Translated Swift PresetSidebar components into React with equivalent UI interactions and state hooks. Preserved standard data-testid strings. Kept Electron IPC architecture in mind for mocked file dialog flows.

### QR Workflow Implementation
- Used `qrcode` and `jsqr` successfully.
- Web API `navigator.mediaDevices.getUserMedia` requires `session.defaultSession.setPermissionRequestHandler` in Electron's main process to auto-allow camera access for the renderer.
- Vitest string filters match literally, so `renderer.qr` won't match `renderer/qr`.
- Redefining `window.mightier` in JSDOM tests requires `Object.defineProperty(window, 'mightier', { configurable: true, ... })` since the setup script freezes it.
