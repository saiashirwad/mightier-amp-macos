# Mightier Amp macOS v1 - Issues & Blockers

## Active Issues

*None currently*

## Resolved Issues

*None yet*

## Hardware QA Blockers

When running without Mighty Air hardware:
- Create `.sisyphus/evidence/f3-hardware-qa/blocked-by-hardware.md`
- Document exact steps, required hardware, expected observations
- Do not claim BLE stories complete without hardware evidence or explicit blocked-by-hardware record

## 2026-05-03 - F3 hardware QA

- Final manual QA is blocked in this environment because `system_profiler SPBluetoothDataType` shows Bluetooth powered on but no Mighty Air/NUX amplifier connected or known.
- Updated `.sisyphus/evidence/f3-hardware-qa/blocked-by-hardware.md` with F3-specific required hardware, exact QA steps, and expected observations for a future hardware run.

## F2 Verification - 2026-05-03

- swift build -Xswiftc -warnings-as-errors: PASS.
- swift test -Xswiftc -warnings-as-errors: PASS, 102/102 tests.
- Code quality blockers: production print() calls in MightierAmp/Views/EffectSlotView.swift:32 and MightierAmp/ViewModels/EffectsChainViewModel.swift:81; force unwrap in MightierAmp/ViewModels/EffectsChainViewModel.swift:33.
- CoreBluetooth is abstracted in Sources/MightierBLE/CoreBluetoothAdapters.swift; AppModel creates the live adapter as composition root.
## 2026-05-03
- `EffectSlotView.swift` is outside the SwiftPM target, so `lsp_diagnostics` reports `EffectSlotViewModel` as unresolved there even though package build/test succeeds.
