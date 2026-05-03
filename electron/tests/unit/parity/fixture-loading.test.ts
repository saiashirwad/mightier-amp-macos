import { existsSync, readFileSync, readdirSync, statSync } from 'node:fs';
import path from 'node:path';
import { describe, expect, it } from 'vitest';

const repoRoot = path.resolve(__dirname, '../../../..');
const electronRoot = path.join(repoRoot, 'electron');
const parityRoot = path.join(electronRoot, 'fixtures/parity');
const swiftFixtureRoot = path.join(repoRoot, 'Tests/Fixtures/FlutterCompatibility');

const swiftFixtureMappings = [
  ['BLEUUIDs.json', 'ble/uuids.json'],
  ['CCMessageFormat.json', 'midi/cc-format.json'],
  ['SysExExamples.json', 'midi/sysex-examples.json'],
  ['MightyAirSlotIDs.json', 'slots/mighty-air-slot-ids.json'],
  ['PresetSingle.json', 'presets/single-valid.json'],
  ['PresetMultiple.json', 'presets/multiple-valid.json'],
  ['StorageEnvelope.json', 'storage/envelope.json'],
  ['QRPrefixAndBase64.json', 'qr/prefix-base64.json']
] as const;

const edgeFixtures = [
  'invalid-preset.json',
  'unknown-fields.json',
  'missing-fields.json',
  'duplicate-names.json',
  'unsupported-effect.json',
  'flutter-library-export.json',
  'presets/invalid-preset.json',
  'presets/invalid-corrupt.json',
  'presets/unknown-fields.json',
  'presets/missing-fields.json',
  'presets/duplicate-names.json',
  'presets/unsupported-effect.json',
  'flutter/library-export.json',
  'export-round-trip/single.json',
  'export-round-trip/multiple.json',
  'qr/image-cases/manifest.json'
] as const;

const corruptFixturePaths = ['corrupt-preset.json', 'presets/corrupt-preset.json'] as const;

describe('Electron parity fixture corpus', () => {
  it('keeps root Swift fixture copies byte-for-byte traceable to FlutterCompatibility sources', () => {
    for (const [swiftName] of swiftFixtureMappings) {
      const swiftFixture = readFileSync(path.join(swiftFixtureRoot, swiftName), 'utf8');
      const electronFixture = readFileSync(path.join(parityRoot, swiftName), 'utf8');

      expect(electronFixture, swiftName).toBe(swiftFixture);
    }
  });

  it('provides organized Electron fixture paths with unchanged JSON semantics', () => {
    for (const [swiftName, electronName] of swiftFixtureMappings) {
      const swiftFixture = JSON.parse(readFileSync(path.join(swiftFixtureRoot, swiftName), 'utf8')) as unknown;
      const electronFixture = JSON.parse(readFileSync(path.join(parityRoot, electronName), 'utf8')) as unknown;

      expect(electronFixture, electronName).toEqual(swiftFixture);
    }
  });

  it('loads every non-corrupt parity JSON fixture recursively', () => {
    const jsonFiles = listFiles(parityRoot).filter((file) => file.endsWith('.json'));
    const corruptFixtureSet = new Set<string>(corruptFixturePaths);

    expect(jsonFiles).toContain('BLEUUIDs.json');
    expect(jsonFiles).toContain('presets/invalid-corrupt.json');

    for (const relativePath of jsonFiles) {
      const text = readFileSync(path.join(parityRoot, relativePath), 'utf8');
      if (corruptFixtureSet.has(relativePath)) {
        expect(() => JSON.parse(text), relativePath).toThrow();
        continue;
      }

      expect(() => JSON.parse(text), relativePath).not.toThrow();
    }
  });

  it('covers required BLE, MIDI, slots, preset, storage, QR, and edge-case categories', () => {
    for (const [, electronName] of swiftFixtureMappings) {
      expect(existsSync(path.join(parityRoot, electronName)), electronName).toBe(true);
    }
    for (const fixtureName of edgeFixtures) {
      expect(existsSync(path.join(parityRoot, fixtureName)), fixtureName).toBe(true);
    }
    for (const fixtureName of corruptFixturePaths) {
      expect(existsSync(path.join(parityRoot, fixtureName)), fixtureName).toBe(true);
    }

    expect(existsSync(path.join(parityRoot, 'qr/image-cases/blank-white-1x1.png'))).toBe(true);
  });

  it('preserves compatibility-sensitive Flutter casing and golden protocol values', () => {
    const ble = readJsonRecord('ble/uuids.json');
    expect(ble.midiServiceGuid).toBe('03b80e5a-ede8-4b33-a751-6ce34ec4c700');
    expect(ble.midiCharacteristicGuid).toBe('7772e5db-3868-4112-a1a9-f2669d106bf3');

    const cc = readJsonRecord('midi/cc-format.json');
    expect(cc.format).toEqual([128, 128, 176, 'controlNumber', 'value']);

    const sysex = readJsonRecord('midi/sysex-examples.json');
    expect(sysex.vendorID).toBe(8721);
    expect(sysex.productVID).toBe(48);

    const slots = readJsonRecord('slots/mighty-air-slot-ids.json');
    expect(slots.slots).toMatchObject([
      { id: 0, keyName: 'gate', name: 'Gate' },
      { id: 1, keyName: 'efx', name: 'EFX' },
      { id: 2, keyName: 'amp', name: 'Amp' },
      { id: 3, keyName: 'cab', name: 'Cabinet' },
      { id: 4, keyName: 'mod', name: 'Modulation' },
      { id: 5, keyName: 'delay', name: 'Delay' },
      { id: 6, keyName: 'reverb', name: 'Reverb' }
    ]);

    const storageEnvelope = readJsonRecord('storage/envelope.json');
    expect(storageEnvelope.Version).toBe(2);
    expect(storageEnvelope.Categories).toHaveLength(1);

    const preset = readJsonRecord('presets/single-valid.json');
    expect(preset.type).toBe('preset-single');
    expect((preset.data as Record<string, unknown>).product_id).toBe('mighty_plug_air');
    expect((preset.data as Record<string, unknown>).inactiveEffects).toBeDefined();

    const qr = readJsonRecord('qr/prefix-base64.json');
    expect(qr.prefix).toBe('nux://MightyAmp:');
  });

  it('documents each fixture family back to Swift tests and source fixtures', () => {
    const readme = readFileSync(path.join(parityRoot, 'README.md'), 'utf8');

    for (const [swiftName, electronName] of swiftFixtureMappings) {
      expect(readme).toContain(swiftName);
      expect(readme).toContain(electronName);
    }

    for (const requiredTrace of [
      'MightierCoreTests.swift',
      'MightierStorageTests.swift',
      'MightierQRTests.swift',
      'corrupt-preset.json',
      'unknown-fields.json',
      'qr/image-cases/manifest.json',
      'export-round-trip/single.json',
      'export-round-trip/multiple.json'
    ]) {
      expect(readme).toContain(requiredTrace);
    }
  });

  it('includes QR image import cases and export round-trip samples', () => {
    const png = readFileSync(path.join(parityRoot, 'qr/image-cases/blank-white-1x1.png'));
    expect([...png.subarray(0, 8)]).toEqual([137, 80, 78, 71, 13, 10, 26, 10]);

    const manifest = readJsonRecord('qr/image-cases/manifest.json');
    expect(manifest.cases).toMatchObject([
      { name: 'valid-generated-qr', expected: 'decode-one-preset' },
      { name: 'blank-image-no-qr', expected: 'noQRCodeFound' },
      { name: 'multiple-qr-ambiguity', expected: 'multipleQRCodesFound' }
    ]);

    const singleRoundTrip = readJsonRecord('export-round-trip/single.json');
    expect(singleRoundTrip.format).toBe('single-export-round-trip');
    expect((singleRoundTrip.input as Record<string, unknown>).type).toBe('preset-single');

    const multipleRoundTrip = readJsonRecord('export-round-trip/multiple.json');
    expect(multipleRoundTrip.format).toBe('multiple-export-round-trip');
    expect((multipleRoundTrip.input as Record<string, unknown>).type).toBe('preset-multiple');
  });
});

function listFiles(directory: string, prefix = ''): string[] {
  const files: string[] = [];
  for (const entry of readdirSync(directory)) {
    const absolutePath = path.join(directory, entry);
    const relativePath = prefix === '' ? entry : `${prefix}/${entry}`;
    if (statSync(absolutePath).isDirectory()) {
      files.push(...listFiles(absolutePath, relativePath));
    } else {
      files.push(relativePath);
    }
  }
  return files;
}

function readJsonRecord(relativePath: string): Record<string, unknown> {
  return JSON.parse(readFileSync(path.join(parityRoot, relativePath), 'utf8')) as Record<string, unknown>;
}
