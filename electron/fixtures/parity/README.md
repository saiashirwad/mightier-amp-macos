# Electron parity fixtures

These fixtures mirror the Swift `Tests/Fixtures/FlutterCompatibility/` corpus and add Electron edge cases for storage, preset import/export, MIDI/BLE, and QR parity. Compatibility-sensitive key casing is intentionally preserved; do not normalize Flutter envelope keys such as `Version`, `Categories`, `product_id`, `fx_type`, or `inactiveEffects`.

## Source mapping

| Electron fixture | Swift / Flutter source |
| --- | --- |
| `BLEUUIDs.json`, `ble/uuids.json` | `Tests/Fixtures/FlutterCompatibility/BLEUUIDs.json`; asserted by `Tests/MightierCoreTests/MightierCoreTests.swift#bleUUIDFixturesMatchProfileConstants`; Flutter `lib/bluetooth/ble_controllers/BLEController.dart` |
| `CCMessageFormat.json`, `midi/cc-format.json` | `Tests/Fixtures/FlutterCompatibility/CCMessageFormat.json`; asserted by `#midiMessageFixturesMatchFlutterByteFormat` and `#ccMessageFormatsGoldenFlutterBytes`; Flutter `NuxDeviceControl.dart#createCCMessage` |
| `SysExExamples.json`, `midi/sysex-examples.json` | `Tests/Fixtures/FlutterCompatibility/SysExExamples.json`; asserted by `#midiMessageFixturesMatchFlutterByteFormat` and `#sysExMessageUsesFlutterCompatibleFraming`; Flutter `communication.dart#createSysExMessage` |
| `MightyAirSlotIDs.json`, `slots/mighty-air-slot-ids.json` | `Tests/Fixtures/FlutterCompatibility/MightyAirSlotIDs.json`; asserted by `#slotIDFixtureMatchesMightyAirProfile`; Flutter `NuxFXID.dart#PlugAirFXID` |
| `PresetSingle.json`, `presets/single-valid.json` | `Tests/Fixtures/FlutterCompatibility/PresetSingle.json`; asserted by `#presetExportFixturesLoadAndValidate` |
| `PresetMultiple.json`, `presets/multiple-valid.json` | `Tests/Fixtures/FlutterCompatibility/PresetMultiple.json`; asserted by `#presetExportFixturesLoadAndValidate` |
| `StorageEnvelope.json`, `storage/envelope.json` | `Tests/Fixtures/FlutterCompatibility/StorageEnvelope.json`; asserted by `#storageEnvelopeFixtureLoadsAndValidates` and storage local library import tests |
| `QRPrefixAndBase64.json`, `qr/prefix-base64.json` | `Tests/Fixtures/FlutterCompatibility/QRPrefixAndBase64.json`; asserted by `#qrFixtureValidatesPrefixPrimaryIDAndAlternateID` and QR decoder tests |
| `invalid-preset.json`, `presets/invalid-preset.json` | Derived from `Tests/MightierStorageTests/MightierStorageTests.swift#malformedDataIsRejected` and `Tests/MightierQRTests/MightierQRTests.swift#invalidPresetJSONIsRejected` |
| `corrupt-preset.json`, `presets/corrupt-preset.json`, `presets/invalid-corrupt.json` | Derived from `Tests/MightierStorageTests/MightierStorageTests.swift#corruptedJSONIsSkippedAndSurfacedAsRecoverableError` |
| `unknown-fields.json`, `presets/unknown-fields.json` | Derived from `Tests/MightierStorageTests/MightierStorageTests.swift#unknownEnvelopeFieldsArePreservedOnOverwrite` |
| `missing-fields.json`, `presets/missing-fields.json` | Derived from `Tests/MightierStorageTests/MightierStorageTests.swift#missingProductIDFallsBackToMightyPlugAir` |
| `duplicate-names.json`, `presets/duplicate-names.json` | Derived from storage import/insert behavior that keeps preset names while insertion may disambiguate display names |
| `unsupported-effect.json`, `presets/unsupported-effect.json` | Derived from `Tests/MightierStorageTests/MightierStorageTests.swift#wrongTypeMissingDataUnsupportedProductAndCanceledDialogAreRejected` and unsupported effect rejection expectations |
| `flutter-library-export.json`, `flutter/library-export.json` | Derived from `Tests/MightierStorageTests/MightierStorageTests.swift#importLocalLibraryEnvelopeAssignsCategoryAndCanInsertAfterConfirmation` |
| `export-round-trip/single.json` | Derived from `#exportSinglePresetUsesFlutterWrapperAndReimportsEquivalentPreset` |
| `export-round-trip/multiple.json` | Derived from `#exportMultiplePresetsUsesFlutterWrapperAndReimportsEquivalentPresets` |
| `qr/image-cases/manifest.json`, `qr/image-cases/blank-white-1x1.png` | Derived from `Tests/MightierQRTests/MightierQRTests.swift#imageImportUsesVisionToDecodeGeneratedQRCode` and `#noQRAndMultipleQRAmbiguityAreRejected` |

## Notes

- Root-level copies of the eight Swift fixture files are byte-for-byte copies for traceability.
- Organized subdirectory copies are provided for Electron domain tests.
- Corrupt preset fixtures are intentionally invalid JSON and must be loaded as text, not parsed.
- QR image fixtures include a PNG no-QR case plus a manifest for generated and multi-QR import scenarios.
