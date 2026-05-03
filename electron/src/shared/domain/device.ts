import { createEffectParameter, type EffectDefinition, type EffectSlot } from './effects';
import { ValidationError } from './errors';

export const MIGHTY_AIR_MIDI_SERVICE_UUID = '03b80e5a-ede8-4b33-a751-6ce34ec4c700';
export const MIGHTY_AIR_MIDI_CHARACTERISTIC_UUID = '7772e5db-3868-4112-a1a9-f2669d106bf3';
export const MIGHTY_AIR_QR_PREFIX = 'nux://MightyAmp:';
export const MIGHTY_AIR_PRIMARY_QR_DEVICE_ID = 11;
export const MIGHTY_AIR_ALTERNATE_QR_DEVICE_ID = 6;
export const MIGHTY_AIR_VENDOR_ID = 8721;
export const MIGHTY_AIR_PRODUCT_VID = 48;
export const MIGHTY_AIR_CHANNEL_CHANGE_CC = 49;

export interface DeviceIdentity {
  readonly productName: string;
  readonly productNameShort: string;
  readonly productStringID: string;
  readonly vendorID: number;
  readonly productVID: number;
  readonly productBLENames: readonly string[];
}

export interface DeviceProfile {
  readonly identity: DeviceIdentity;
  readonly channelsCount: number;
  readonly effectsChainLength: number;
  readonly amplifierSlotIndex: number;
  readonly cabinetSlotIndex: number;
  readonly channelChangeCC: number;
  readonly primaryQRDeviceID: number;
  readonly alternateQRDeviceIDs: readonly number[];
  readonly qrPrefix: string;
  readonly bleServiceUUID: string;
  readonly bleMIDICharacteristicUUID: string;
  readonly effectsChain: readonly EffectSlot[];
  readonly effectDefinitionsBySlot: Readonly<Record<number, readonly EffectDefinition[]>>;
}

export const mightyAirIdentity: DeviceIdentity = {
  productName: 'NUX Mighty Plug/Air',
  productNameShort: 'Mighty Plug/Air',
  productStringID: 'mighty_plug_air',
  vendorID: MIGHTY_AIR_VENDOR_ID,
  productVID: MIGHTY_AIR_PRODUCT_VID,
  productBLENames: ['NUX MIGHTY PLUG', 'NUX MIGHTY AIR', 'NUX NGA-10W']
};

export const mightyAirEffectsChain: readonly EffectSlot[] = [
  { id: 0, kind: 'Gate', keyName: 'gate', isSwitchable: true },
  { id: 1, kind: 'EFX', keyName: 'efx', isSwitchable: true },
  { id: 2, kind: 'Amp', keyName: 'amp', isSwitchable: false },
  { id: 3, kind: 'Cabinet', keyName: 'cab', isSwitchable: false },
  { id: 4, kind: 'Modulation', keyName: 'mod', isSwitchable: true },
  { id: 5, kind: 'Delay', keyName: 'delay', isSwitchable: true },
  { id: 6, kind: 'Reverb', keyName: 'reverb', isSwitchable: true }
];

const threshold = createEffectParameter({ handle: 'threshold', displayName: 'Threshold', midiCC: 23 });
const decay = createEffectParameter({ handle: 'decay', displayName: 'Decay', midiCC: 24 });
const gain = createEffectParameter({ handle: 'gain', displayName: 'Gain', midiCC: 79 });
const master = createEffectParameter({ handle: 'master', displayName: 'Master', midiCC: 81, isMasterVolume: true });
const level = createEffectParameter({ handle: 'level', displayName: 'Level' });

export const mightyAirEffectDefinitionsBySlot: Readonly<Record<number, readonly EffectDefinition[]>> = {
  0: [{ id: 0, slotID: 0, name: 'Noise Gate', parameters: [threshold, decay] }],
  1: [
    { id: 0, slotID: 1, name: 'Touch Wah', parameters: [] },
    { id: 1, slotID: 1, name: 'Uni-Vibe', parameters: [] },
    { id: 13, slotID: 1, name: 'Rose Comp', parameters: [] }
  ],
  2: [
    { id: 0, slotID: 2, name: 'Jazz Clean', parameters: [gain, master] },
    { id: 1, slotID: 2, name: 'Deluxe Reverb', parameters: [gain, master] }
  ],
  3: [{ id: 0, slotID: 3, name: 'V1960', parameters: [level] }],
  4: [{ id: 0, slotID: 4, name: 'PH100', parameters: [] }],
  5: [{ id: 0, slotID: 5, name: 'Analog Delay', parameters: [] }],
  6: [{ id: 0, slotID: 6, name: 'Room Reverb', parameters: [] }]
};

export const mightyAirProfile: DeviceProfile = {
  identity: mightyAirIdentity,
  channelsCount: 7,
  effectsChainLength: 7,
  amplifierSlotIndex: 2,
  cabinetSlotIndex: 3,
  channelChangeCC: MIGHTY_AIR_CHANNEL_CHANGE_CC,
  primaryQRDeviceID: MIGHTY_AIR_PRIMARY_QR_DEVICE_ID,
  alternateQRDeviceIDs: [MIGHTY_AIR_ALTERNATE_QR_DEVICE_ID],
  qrPrefix: MIGHTY_AIR_QR_PREFIX,
  bleServiceUUID: MIGHTY_AIR_MIDI_SERVICE_UUID,
  bleMIDICharacteristicUUID: MIGHTY_AIR_MIDI_CHARACTERISTIC_UUID,
  effectsChain: mightyAirEffectsChain,
  effectDefinitionsBySlot: mightyAirEffectDefinitionsBySlot
};

export function validateDeviceProfileEffectsChain(profile: DeviceProfile): void {
  if (profile.effectsChain.length !== profile.effectsChainLength) {
    throw new ValidationError('invalidEffectSlot', `Invalid effect chain length ${profile.effectsChain.length}`, {
      id: profile.effectsChain.length
    });
  }

  for (let index = 0; index < profile.effectsChainLength; index += 1) {
    const slot = profile.effectsChain[index];
    if (slot?.id !== index) {
      throw new ValidationError('invalidEffectSlot', `Invalid effect slot id ${slot?.id ?? 'missing'} at index ${index}`, {
        id: slot?.id ?? index
      });
    }
  }
}

export function validateQRDeviceID(profile: DeviceProfile, deviceID: number): void {
  if (deviceID !== profile.primaryQRDeviceID && !profile.alternateQRDeviceIDs.includes(deviceID)) {
    throw new ValidationError('unsupportedQRDeviceID', `Unsupported QR device ID ${deviceID}`, { deviceID });
  }
}

export function validateQRPrefix(profile: DeviceProfile, prefix: string): void {
  if (prefix !== profile.qrPrefix) {
    throw new ValidationError('unsupportedQRPrefix', `Unsupported QR prefix ${prefix}`, { prefix });
  }
}
