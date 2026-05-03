# Mightier Amp Parity Matrix

Comprehensive workflow and behavior mapping from Swift implementation to Electron + React rewrite.

## 1. Core Connection & BLE Workflows

| Workflow | Swift Source | Test Path | Electron Target Module/Component | Fixture | Mocked BLE Expectation | Hardware QA Required | Acceptance Command |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Connection Status Banner** | `ConnectionStatusView.swift` | `MightierAmpUITests` | `ConnectionStatus` (React) | N/A | BLE state transitions observed | YES | `npm run test:ui` |
| **BLE Scan Start/Stop** | `BLEManager.swift`, `DeviceListView.swift` | `MightierBLETests` | `BLEManager` (Main), `DeviceList` (React) | `BLEUUIDs.json` | `startScanning`, `stopScanning` calls | YES | `npm run test:ble` |
| **Device Detection (Handshake)** | `DeviceDetectionService.swift` | `MightierBLETests` | `DeviceDiscovery` (Main) | `SysExExamples.json` | Firmware identity request/response | YES | `npm run test:ble` |
| **MIDI Write Queue (Rate Limit)** | `MIDIWriteQueue.swift` | `MightierBLETests` | `MIDIQueue` (Main) | N/A | 10ms interval enforcement | NO | `npm run test:midi` |
| **Connect/Disconnect Flow** | `BLEManager.swift`, `AppModel.swift` | `MightierBLETests` | `BLEManager` (Main) | N/A | `didConnect`, `didDisconnect` events | YES | `npm run test:ble` |

## 2. Preset & Protocol Workflows

| Workflow | Swift Source | Test Path | Electron Target Module/Component | Fixture | Mocked BLE Expectation | Hardware QA Required | Acceptance Command |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Preset Binary Parsing** | `PresetDataIndexPlugAir` | `MightierCoreTests` | `MightyAirProtocol` (Main) | `SysExExamples.json` | Binary-to-model mapping | NO | `npm run test:core` |
| **Preset Chunk Assembly** | `PlugAirCommunication.swift` | `MightierCoreTests` | `PresetAssembler` (Main) | `SysExExamples.json` | Nibble-based chunk handling | NO | `npm run test:core` |
| **Local Preset Save** | `PresetSidebarView.swift`, `PresetStorageService.swift` | `MightierStorageTests` | `PresetStore` (Main), `Sidebar` (React) | `StorageEnvelope.json` | File system write (UUID-named) | NO | `npm run test:storage` |
| **Preset Search/Filter/Delete** | `PresetSidebarView.swift` | `PresetSidebarViewModelTests` | `Sidebar` (React) | `PresetMultiple.json` | Case-insensitive string match | NO | `npm run test:storage` |
| **Preset Import Preview** | `ImportPreviewSheet` | `MightierStorageTests` | `ImportModal` (React) | `PresetSingle.json` | File read and model validation | NO | `npm run test:storage` |
| **Preset Export (Single/All)** | `PresetExportService.swift` | `MightierStorageTests` | `ExportService` (Main) | `StorageEnvelope.json` | JSON serialization | NO | `npm run test:storage` |
| **Save Confirmation (Device)** | `SaveConfirmationView.swift` | `MightierAmpUITests` | `SaveModal` (React) | N/A | MIDI save-to-channel write | YES | `npm run test:ui` |

## 3. Editor & UI Workflows

| Workflow | Swift Source | Test Path | Electron Target Module/Component | Fixture | Mocked BLE Expectation | Hardware QA Required | Acceptance Command |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **7-Slot Effects Chain** | `EffectsChainView.swift` | `EffectsChainViewModelTests` | `EffectsChain` (React) | `MightyAirSlotIDs.json` | State sync with hardware | YES | `npm run test:ui` |
| **Parameter Editor (Sliders)** | `ParameterEditorView.swift` | `MightierAmpUITests` | `ParameterEditor` (React) | `CCMessageFormat.json` | CC write on slider release | YES | `npm run test:ui` |
| **Effect Type Switching** | `EffectsChainViewModel.swift` | `EffectsChainViewModelTests` | `EffectsChain` (React) | `MightyAirSlotIDs.json` | Switchability rules enforcement | YES | `npm run test:ui` |
| **Channel Selector (A/B/C/D)** | `ChannelSelectorView.swift` | `MightierAmpUITests` | `ChannelTabs` (React) | N/A | MIDI channel change write | YES | `npm run test:ui` |
| **Error/Permission States** | `SupportViews.swift`, `ContentView.swift` | `MightierAmpUITests` | `ErrorBoundary` (React) | N/A | State-driven conditional render | NO | `npm run test:ui` |

## 4. QR & Sharing Workflows

| Workflow | Swift Source | Test Path | Electron Target Module/Component | Fixture | Mocked BLE Expectation | Hardware QA Required | Acceptance Command |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **QR Generation (Share)** | `QRCodeViews.swift`, `MightierQR` | `MightierQRTests` | `QRGenerator` (Main/React) | `QRPrefixAndBase64.json` | `nux://` payload construction | NO | `npm run test:qr` |
| **QR Camera Scan** | `QRScanSheet` | `MightierQRTests` | `QRScanner` (React) | N/A | Camera permission and decode | NO | `npm run test:qr` |
| **QR Image Import Fallback** | `QRScanSheet` | `MightierQRTests` | `QRImagePicker` (React) | `QRPrefixAndBase64.json` | Static image QR detection | NO | `npm run test:qr` |

## 5. Summary Metrics
- **Total Workflow Surfaces**: 22
- **Hardware QA Dependencies**: 11 (50%)
- **Flutter Compatibility Anchors**: 10 (Fixtures)
