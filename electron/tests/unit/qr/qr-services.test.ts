import { readFileSync } from 'node:fs';
import path from 'node:path';
import { describe, expect, it } from 'vitest';
import { fromPresetJson, type PresetExport, type PresetJson } from '../../../src/shared/domain';
import { QRGenerator } from '../../../src/shared/qr/QRGenerator';
import { QRDecoder, QRValidationError } from '../../../src/shared/qr/QRDecoder';
import { QRImageImporter } from '../../../src/shared/qr/QRImageImporter';

const fixturesRoot = path.resolve(__dirname, '../../../fixtures/parity');

describe('QRGenerator and QRDecoder', () => {
  it('generates nux://MightyAmp binary QR strings and decodes them', () => {
    const preset = fixturePreset('presets/single-valid.json');
    const generated = new QRGenerator().generateBinary(preset);

    expect(generated.qr.startsWith('nux://MightyAmp:')).toBe(true);
    expect(generated.payloadBytes.slice(0, 2)).toEqual([11, 2]);
    expect(new QRDecoder().decode(generated.qr).format).toEqual({ kind: 'flutterBinary', deviceID: 11, firmwareVersion: 2 });
  });

  it('validates parity prefix/base64 fixture headers', () => {
    const fixture = readJson<{ samples: Array<{ qr: string; deviceID: number; firmwareVersion: number }> }>('qr/prefix-base64.json');
    const decoded = new QRDecoder().decode(fixture.samples[0]!.qr);
    expect(decoded.format).toEqual({ kind: 'flutterBinary', deviceID: fixture.samples[0]!.deviceID, firmwareVersion: fixture.samples[0]!.firmwareVersion });
  });

  it('decodes JSON QR payloads from base64 and rejects bad prefixes', () => {
    const preset = fixturePreset('presets/single-valid.json');
    const decoder = new QRDecoder();
    expect(decoder.decode(new QRGenerator().generateJson(preset).qr).format).toEqual({ kind: 'presetJSON' });
    expect(() => decoder.decode('bad://MightyAmp:AAAA')).toThrow(QRValidationError);
  });
});

describe('QRImageImporter', () => {
  it('validates image import paths by detecting exactly one embedded QR payload', () => {
    const qr = readJson<{ samples: Array<{ qr: string }> }>('qr/prefix-base64.json').samples[0]!.qr;
    const importer = new QRImageImporter();
    expect(importer.importPresetFromImageData(Buffer.from(`fake image ${qr}`)).format.kind).toBe('flutterBinary');
    expect(() => importer.importPresetFromImageData(readFileSync(path.join(fixturesRoot, 'qr/image-cases/blank-white-1x1.png')))).toThrow(QRValidationError);
    expect(() => importer.importPresetFromImageData(Buffer.from(`${qr}\n${qr}`))).toThrow(QRValidationError);
  });
});

function fixturePreset(relativePath: string) {
  return fromPresetJson(readJson<PresetExport<PresetJson>>(relativePath).data);
}

function readJson<T>(relativePath: string): T {
  return JSON.parse(readFileSync(path.join(fixturesRoot, relativePath), 'utf8')) as T;
}
