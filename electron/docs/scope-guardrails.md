# Mightier Amp macOS Scope Guardrails

This document establishes explicit boundaries and exclusions for the Electron + React rewrite of Mightier Amp (macOS) to prevent scope creep and ensure 100% parity with the existing Swift implementation.

## Milestone 1 Guardrails

### 1. No Redesign
- **Constraint**: MUST NOT redesign the UX beyond what is required for a standard Electron/React implementation.
- **Rationale**: The goal is functional parity. Layout, spacing, and interaction patterns must match the existing Swift app's `NavigationSplitView` architecture.

### 2. Mighty Air Focus
- **Constraint**: MUST NOT implement Compressor or EQ slots in the UI for Mighty Air v1.
- **Constraint**: MUST NOT add support for other NUX models (e.g., Mighty Plug Pro, Mighty Space) in this milestone.
- **Rationale**: The existing app is hardcoded for the 7-slot Mighty Air chain.

### 3. Platform Limits
- **Constraint**: MUST NOT add Windows or Linux parity in Milestone 1.
- **Constraint**: MUST NOT expose CoreMIDI, USB MIDI, or DAW integration.
- **Rationale**: v1 is a macOS-only, BLE-only desktop experience.

### 4. Technical Boundaries
- **Constraint**: MUST NOT change the preset schema.
- **Constraint**: MUST NOT introduce cloud sync, user accounts, or community sharing.
- **Constraint**: MUST NOT expose raw BLE/MIDI APIs to the React renderer; all hardware interaction must be proxied through the Electron main process via `ContextBridge`.

### 5. Dependency Discipline
- **Constraint**: MUST NOT add third-party BLE libraries for the main process; continue using the custom Swift BLE helper for native CoreBluetooth access.
- **Constraint**: MUST NOT use custom UI component libraries that deviate from the native macOS aesthetic.

## Prohibited Features (Milestone 1)
| Feature Category | Prohibited Item |
| :--- | :--- |
| **MIDI** | CoreMIDI Endpoints, USB MIDI, DAW Plugin (AU/VST) |
| **Devices** | Mighty Plug Pro (9-slot), Mighty Space, Multi-amp management |
| **Social** | Cloud backup, Account login, Preset sharing hub |
| **Audio** | Jam tracks, Audio playback, Metronome (unless in firmware) |
| **Platform** | iOS parity, Windows support, Linux support |

## Acceptance Principle
A feature is only considered "done" if it passes the same automated test scenarios as the Swift implementation and shows identical behavior on real Mighty Air hardware.
