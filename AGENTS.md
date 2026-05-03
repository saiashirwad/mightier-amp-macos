# Mightier Amp for macOS

please use the installed skills

Native macOS application in Swift that controls NUX Mighty guitar amplifiers via Bluetooth LE MIDI. Replaces the existing Flutter-based Mightier Amp with a macOS-native experience, starting with the Mighty Air (BLE-only).

## Project Overview

- **App Name**: Mightier Amp
- **Bundle ID**: app.mighty.MightierAmp
- **Minimum macOS**: 13 Ventura
- **UI Framework**: SwiftUI + MVVM (with AppKit adapters for status item/file panels)
- **BLE**: Direct CoreBluetooth (no CoreMIDI endpoint for v1)
- **Dependencies**: Apple frameworks only (CoreBluetooth, CoreImage, AVFoundation)
- **Architecture**: Swift package modules + Xcode app target

## Modules

- `MightierCore` - Domain models, preset protocol, MIDI messages
- `MightierBLE` - BLE scan/connect, CoreBluetooth abstractions
- `MightierStorage` - Local preset storage, import/export JSON
- `MightierQR` - QR code generation and scanning
- `MightierAmp` - Xcode macOS SwiftUI app target

## Reference Materials

- **Flutter source**: `/tmp/mightier_amp/` (cloned from GitHub)
- **Work plan**: `.sisyphus/plans/mightier-amp-macos-v1.md`
- **BLE MIDI service**: `03b80e5a-ede8-4b33-a751-6ce34ec4c700`
- **MIDI characteristic**: `7772e5db-3868-4112-a1a9-f2669d106bf3`
- **Mighty Air**: BLE-only, 4 channels (A/B/C/D), 7-slot effects chain

## Quick Commands

```bash
# Build
swift build -Xswiftc -warnings-as-errors

# Test
swift test -Xswiftc -warnings-as-errors

# Xcode build
xcodebuild -project MightierAmp.xcodeproj -scheme MightierAmp -configuration Debug SWIFT_TREAT_WARNINGS_AS_ERRORS=YES build
```
