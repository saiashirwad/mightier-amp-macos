# Mightier Amp for macOS

please use the installed skills

macOS desktop application built with Electron + React + TypeScript that controls NUX Mighty guitar amplifiers via Bluetooth LE MIDI. Replaces the existing Flutter-based Mightier Amp with a macOS desktop experience, starting with the Mighty Air (BLE-only).

## Project Overview

- **App Name**: Mightier Amp
- **Bundle ID**: app.mighty.MightierAmp
- **Minimum macOS**: 13 Ventura
- **UI Framework**: React + TypeScript (Electron renderer) with Electron main/preload for native integration
- **BLE**: Direct CoreBluetooth (no CoreMIDI endpoint for v1)
- **Dependencies**: Electron + React + TypeScript; native BLE via Swift CoreBluetooth helper process
- **Architecture**: Electron app + Swift BLE helper + TypeScript domain/storage/QR services

## Modules

- `MightierCore` - Domain models, preset protocol, MIDI messages
- `MightierBLE` - BLE scan/connect, CoreBluetooth abstractions
- `MightierStorage` - Local preset storage, import/export JSON
- `MightierQR` - QR code generation and scanning
- `MightierElectron` - Electron + React app target

## Reference Materials

- **Flutter source**: `/tmp/mightier_amp/` (cloned from GitHub)
- **Work plan**: `.sisyphus/plans/mightier-amp-macos-v1.md`
- **BLE MIDI service**: `03b80e5a-ede8-4b33-a751-6ce34ec4c700`
- **MIDI characteristic**: `7772e5db-3868-4112-a1a9-f2669d106bf3`
- **Mighty Air**: BLE-only, 4 channels (A/B/C/D), 7-slot effects chain

## Quick Commands

```bash
# Build Electron app
npm --prefix electron run build

# Test Electron app
npm --prefix electron test

# Package macOS app
npm --prefix electron run package:mac
```
