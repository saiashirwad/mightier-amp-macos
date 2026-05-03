# F3 Hardware QA - Blocked by Hardware

Date: 2026-05-03

## Verdict

F3 manual QA is blocked because no physical NUX Mighty Air amplifier is available in this environment.

## Hardware availability check

- macOS Bluetooth controller is present and powered on.
- `system_profiler SPBluetoothDataType` shows connected/known Bluetooth devices, but no Mighty Air, NUX Mighty Air, NUX MIGHTY AIR, NUX NGA-10W, or Mighty Plug/Air device is present.
- `blueutil` is not installed, so the available non-invasive check was macOS System Profiler enumeration.
- No BLE connection attempt was made because the target amplifier was not discoverable/available and the Bluetooth skill forbids auto-connecting to unknown devices.

## Required hardware

- One powered NUX Mighty Air amplifier with Bluetooth LE enabled.
- A macOS 13+ machine running the Mightier Amp app.
- Permission to pair/connect to the amplifier and change a safe, reversible parameter.
- Optional: a known-good preset or QR image for import/export comparison.

## Exact QA steps to run when hardware is available

1. Launch the Mightier Amp macOS app.
2. Confirm the Bluetooth permission prompt appears if the app has not already been granted permission.
3. Start BLE scanning from the app.
4. Confirm the scan finds the Mighty Air device by name.
5. Connect to the Mighty Air device.
6. Confirm the BLE MIDI service `03b80e5a-ede8-4b33-a751-6ce34ec4c700` is discovered.
7. Confirm the MIDI characteristic `7772e5db-3868-4112-a1a9-f2669d106bf3` is discovered and notifications are enabled.
8. Read/display device identity information, including device name and firmware where available.
9. Confirm the 7-slot Mighty Air effects chain is visible: Gate, EFX, Amp, Cabinet, Modulation, Delay, Reverb.
10. Select each slot and confirm the app updates the selected slot state.
11. Change one safe parameter, such as a small Reverb or Delay level adjustment, and confirm MIDI writes are batched on release rather than sent on every slider tick.
12. Save the current preset to a device channel A/B/C/D after confirmation.
13. Load the same preset from the device channel and confirm the UI reflects the stored values.
14. Generate a QR code for the current preset.
15. Import the generated QR preset and confirm it decodes back into the same preset data.
16. Disconnect from the amplifier.
17. Reconnect to the same amplifier and confirm device identity and preset controls still work.
18. Capture logs and screenshots under `.sisyphus/evidence/f3-hardware-qa/`.

## Expected observations

- App launches successfully.
- Bluetooth permission request appears when permission is not yet granted.
- Scan finds the Mighty Air device.
- Connect succeeds without falling back to CoreMIDI or USB MIDI.
- Device info displays the amplifier name and firmware where firmware response is available.
- The app presents exactly the 7-slot Mighty Air v1 chain.
- Slot selection changes the focused editor panel.
- Parameter changes are sent over BLE MIDI only after release/batched commit.
- Save-to-channel requires confirmation and succeeds for A/B/C/D.
- Load-from-channel restores the saved preset values.
- QR generation creates a scannable preset QR.
- QR import reconstructs the preset without corrupting local storage.
- Disconnect/reconnect returns to a usable connected state.

## Checklist status

1. App launches successfully - BLOCKED-BY-HARDWARE for end-to-end QA
2. Bluetooth permission request appears - BLOCKED-BY-HARDWARE for end-to-end QA
3. Scan finds Mighty Air device - BLOCKED-BY-HARDWARE
4. Connect succeeds - BLOCKED-BY-HARDWARE
5. Device info displayed (name, firmware) - BLOCKED-BY-HARDWARE
6. 7-slot effects chain visible - BLOCKED-BY-HARDWARE for hardware session
7. Can select slots - BLOCKED-BY-HARDWARE for hardware session
8. Can adjust parameters (batch on release) - BLOCKED-BY-HARDWARE
9. Can save preset to device channel - BLOCKED-BY-HARDWARE
10. Can load preset from device channel - BLOCKED-BY-HARDWARE
11. Can generate QR for preset - BLOCKED-BY-HARDWARE for hardware session
12. Can import QR preset - BLOCKED-BY-HARDWARE for hardware session
13. Disconnect/reconnect works - BLOCKED-BY-HARDWARE

## Evidence captured in this environment

- Hardware availability check: `system_profiler SPBluetoothDataType`
- Result: Bluetooth is on; no Mighty Air/NUX amplifier appears in the connected or known device list.
- Evidence location: `.sisyphus/evidence/f3-hardware-qa/blocked-by-hardware.md`
