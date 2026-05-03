import { readFileSync } from 'node:fs';
import path from 'node:path';
import { describe, expect, it } from 'vitest';
import {
  fromPresetEnvelopeJson,
  fromPresetJson,
  toPresetExportJson,
  toPresetEnvelopeJson,
  toPresetJson,
  validatePreset,
  validatePresetEnvelope,
  validateEffectParameterValue,
  createEffectParameter,
  fromPresetExportJson,
  ValidationError,
  type PresetEnvelopeJson,
  type PresetJsonEffect,
  type PresetJson,
  type PresetExport
} from '../../../src/shared/domain';

const parityRoot = path.resolve(__dirname, '../../../fixtures/parity');

describe('Preset JSON domain parity', () => {
  it('round-trips Flutter-compatible single preset casing and effect fields', () => {
    const fixture = readJson<PresetExport<PresetJson>>('presets/single-valid.json');
    const preset = fromPresetJson(fixture.data);

    validatePreset(preset);

    const fixtureEfx = fixture.data.efx as PresetJsonEffect | undefined;
    expect(preset.productID).toBe('mighty_plug_air');
    expect(preset.effects.efx?.fxType).toBe(fixtureEfx?.fx_type);
    expect(toPresetJson(preset)).toEqual(fixture.data);
  });

  it('round-trips Flutter-compatible storage envelope casing', () => {
    const fixture = readJson<PresetEnvelopeJson>('storage/envelope.json');
    const envelope = fromPresetEnvelopeJson(fixture);

    validatePresetEnvelope(envelope);

    expect(envelope.version).toBe(2);
    expect(toPresetEnvelopeJson(envelope)).toEqual(fixture);
  });

  it('round-trips Swift-style preset export wrappers', () => {
    const fixture = readJson<PresetExport<PresetJson>>('presets/single-valid.json');

    expect(toPresetExportJson(fromPresetExportJson(fixture))).toEqual(fixture);
  });

  it('exposes parameter range and structured validation errors', () => {
    const parameter = createEffectParameter({ handle: 'gain', displayName: 'Gain', minimumValue: 10, maximumValue: 20 });

    expect(parameter.range).toEqual([10, 20]);
    expect(() => validateEffectParameterValue(parameter, 25)).toThrow(ValidationError);
  });
});

function readJson<T>(relativePath: string): T {
  return JSON.parse(readFileSync(path.join(parityRoot, relativePath), 'utf8')) as T;
}
