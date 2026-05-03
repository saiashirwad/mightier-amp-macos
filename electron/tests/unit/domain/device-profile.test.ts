import { readFileSync } from 'node:fs';
import path from 'node:path';
import { describe, expect, it } from 'vitest';
import {
  MIGHTY_AIR_QR_PREFIX,
  mightyAirProfile,
  validateDeviceProfileEffectsChain,
  validateQRDeviceID,
  validateQRPrefix,
  ValidationError
} from '../../../src/shared/domain';

const parityRoot = path.resolve(__dirname, '../../../fixtures/parity');

describe('Mighty Air device domain parity', () => {
  it('matches Swift slot ID fixture ordering and switchability', () => {
    const fixture = readJson<{ slots: Array<{ id: number; keyName: string; name: string; switchable: boolean }> }>('slots/mighty-air-slot-ids.json');

    expect(mightyAirProfile.effectsChain.map((slot) => ({
      id: slot.id,
      keyName: slot.keyName,
      name: slot.kind,
      switchable: slot.isSwitchable
    }))).toEqual(fixture.slots);

    validateDeviceProfileEffectsChain(mightyAirProfile);
  });

  it('matches Swift QR prefix and supported device IDs', () => {
    const fixture = readJson<{ prefix: string; deviceIDs: { primary: number; alternate: number } }>('qr/prefix-base64.json');

    expect(MIGHTY_AIR_QR_PREFIX).toBe(fixture.prefix);
    expect(mightyAirProfile.primaryQRDeviceID).toBe(fixture.deviceIDs.primary);
    expect(mightyAirProfile.alternateQRDeviceIDs).toEqual([fixture.deviceIDs.alternate]);
    expect(() => validateQRPrefix(mightyAirProfile, fixture.prefix)).not.toThrow();
    expect(() => validateQRDeviceID(mightyAirProfile, fixture.deviceIDs.primary)).not.toThrow();
    expect(() => validateQRDeviceID(mightyAirProfile, fixture.deviceIDs.alternate)).not.toThrow();
  });

  it('exposes Swift-shaped validation errors for unsupported QR input', () => {
    expect(() => validateQRPrefix(mightyAirProfile, 'bad:')).toThrow(ValidationError);
    expect(() => validateQRDeviceID(mightyAirProfile, 99)).toThrow(ValidationError);
  });
});

function readJson<T>(relativePath: string): T {
  return JSON.parse(readFileSync(path.join(parityRoot, relativePath), 'utf8')) as T;
}
