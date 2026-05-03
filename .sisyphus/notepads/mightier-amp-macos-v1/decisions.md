# Mightier Amp macOS v1 - Decisions

## Architecture Decisions

### SwiftPM + Xcode Hybrid
- Core logic in Swift package modules for testability
- App bundle, entitlements, and SwiftUI lifecycle in Xcode project
- This allows `swift build`/`swift test` for core while still having native macOS app

### BLE Abstraction Layer
- `CentralManaging`, `PeripheralRepresenting`, `CharacteristicRepresenting` protocols
- Production adapters wrap CoreBluetooth
- Fakes for testing without hardware

### MIDI Queue
- Rate-limited with injectable clock
- 10ms minimum between writes
- Flush on disconnect
- `.withResponse` for critical SysEx, `.withoutResponse` for realtime CC

### Device Detection
- Firmware request on connect
- Parse firmware byte at index 9
- BLE name matching: `NUX MIGHTY PLUG`, `NUX MIGHTY AIR`, `NUX NGA-10W`
- Graceful unknown device handling

### Preset Storage
- UUID-based filenames for safety
- Atomic writes
- Corruption recovery (skip bad files, don't crash)
- Flutter-compatible JSON format
