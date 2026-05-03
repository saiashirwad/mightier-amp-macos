import { readFileSync } from 'node:fs';
import path from 'node:path';
import { describe, expect, it } from 'vitest';
import { fromPresetEnvelopeJson, fromPresetJson, toPresetJson, validatePresetEnvelope, type PresetExport, type PresetJson } from '../../../src/shared/domain';
import { PresetImportService } from '../../../src/main/storage/PresetImportService';
import { PresetExportService } from '../../../src/main/storage/PresetExportService';
import { QRDecoder } from '../../../src/shared/qr/QRDecoder';

const fixturesRoot = path.resolve(__dirname, '../../../fixtures/parity');

describe('Storage and QR parity fixtures', () => {
  it('imports Flutter library envelope and re-exports single wrapper casing', () => {
    const importer = new PresetImportService();
    const preview = importer.previewImport(readFixture('storage/envelope.json'));
    const envelope = fromPresetEnvelopeJson(readJson('storage/envelope.json'));

    validatePresetEnvelope(envelope);
    expect(preview.format).toBe('localLibraryEnvelope');
    expect(new PresetExportService().exportSinglePreset(preview.presets[0]!)).toEqual({ type: 'preset-single', data: toPresetJson(preview.presets[0]!) });
  });

  it('decodes QR prefix/base64 fixture with supported primary and alternate IDs', () => {
    const fixture = readJson<{ samples: Array<{ qr: string; deviceID: number }> }>('qr/prefix-base64.json');
    const decoder = new QRDecoder();
    expect(fixture.samples.map((sample) => decoder.decode(sample.qr).format)).toEqual([
      { kind: 'flutterBinary', deviceID: 11, firmwareVersion: 2 },
      { kind: 'flutterBinary', deviceID: 6, firmwareVersion: 2 }
    ]);
  });

  it('round-trips export fixtures through import preview', () => {
    const importer = new PresetImportService();
    const single = readJson<{ input: PresetExport<PresetJson>; expectedReimport: PresetJson }>('export-round-trip/single.json');
    expect(toPresetJson(importer.previewImport(JSON.stringify(single.input)).presets[0]!)).toEqual(single.expectedReimport);
    expect(fromPresetJson(single.expectedReimport).productID).toBe('mighty_plug_air');
  });
});

function readFixture(relativePath: string): string {
  return readFileSync(path.join(fixturesRoot, relativePath), 'utf8');
}

function readJson<T>(relativePath: string): T {
  return JSON.parse(readFixture(relativePath)) as T;
}
