import { MIGHTY_AIR_PRODUCT_VID, MIGHTY_AIR_VENDOR_ID } from '../domain/device';
import { MIDIMessageError } from './errors';

export const midiMessageValues = {
  controlChange: 0xb0,
  sysExStart: 0xf0,
  sysExEnd: 0xf7
} as const;

export const cherubSysExMessageID = {
  rollCall: 0,
  deviceSpecific: 7
} as const;

export const deviceMessageID = {
  requestFirmware: 0,
  requestMIDIParameter: 0,
  getMIDIParameter: 1,
  setMIDIParameter: 2,
  requestCurrentCC: 3,
  requestCurrentNRPN: 4,
  systemControl: 5,
  requestPreset: 6,
  getPreset: 7,
  setPreset: 8,
  requestCurrentLoop: 9,
  project: 16,
  requestManufacturer: 22,
  getManufacturer: 23,
  setManufacturer: 24,
  setPresetName: 32,
  nullData: 80,
  parameterData: 81,
  cabDataSet: 88,
  cabDataGet: 89,
  crcNameGet: 92,
  cabLevelGet: 94,
  cabLowCutGet: 96,
  cabHighCutGet: 98,
  openTapLED: 10,
  padRequestCurrentCC: 19,
  hardwareTest: 100,
  dfuEnter: 102,
  systemState: 103,
  dfuDataSet: 104,
  dfuDataGet: 105
} as const;

export interface MIDIMessage {
  readonly bytes: readonly number[];
}

export interface CCMessage extends MIDIMessage {
  readonly controlNumber: number;
  readonly value: number;
}

export interface SysExMessage extends MIDIMessage {
  readonly vendorID: number;
  readonly productVID: number;
  readonly sysExMessageID: number;
  readonly deviceMessageID: number;
  readonly payload: readonly number[];
}

export interface BLEMIDIPacket {
  readonly bytes: readonly number[];
}

export function createCCMessage(controlNumber: number, value: number): CCMessage {
  const validControlNumber = validateSevenBit(controlNumber, 'controlNumber');
  const validValue = validateSevenBit(value, 'value');
  return {
    controlNumber: validControlNumber,
    value: validValue,
    bytes: [0x80, 0x80, midiMessageValues.controlChange, validControlNumber, validValue]
  };
}

export function createUICcMessage(controlNumber: number, value: number, sourceRange?: readonly [number, number]): CCMessage {
  const midiValue = sourceRange === undefined ? clampedSevenBit(value) : clampedSevenBitFromRange(value, sourceRange);
  return createCCMessage(controlNumber, midiValue);
}

export function createSysExMessage(options: {
  deviceMessageID: number;
  payload: readonly number[];
  vendorID?: number;
  productVID?: number;
  sysExMessageID?: number;
}): SysExMessage {
  if (options.payload.length === 0) {
    throw new MIDIMessageError('emptySysExPayload', 'SysEx payload must not be empty');
  }

  const vendorID = validateSixteenBit(options.vendorID ?? MIGHTY_AIR_VENDOR_ID, 'vendorID');
  const productVID = validateSixteenBit(options.productVID ?? MIGHTY_AIR_PRODUCT_VID, 'productVID');
  const sysExMessageID = validateThreeBit(options.sysExMessageID ?? cherubSysExMessageID.deviceSpecific, 'sysExMessageID');
  const messageID = validateSevenBit(options.deviceMessageID, 'deviceMessageID');
  const payload = options.payload.map((byte, index) => validateSevenBit(byte, `payload[${index}]`));

  return {
    vendorID,
    productVID,
    sysExMessageID,
    deviceMessageID: messageID,
    payload,
    bytes: [
      0x80,
      0x80,
      midiMessageValues.sysExStart,
      0,
      vendorID & 0x00ff,
      (vendorID >> 8) & 0x00ff,
      productVID & 0x00ff,
      (productVID >> 8) & 0x00ff,
      sysExMessageID << 4,
      messageID,
      ...payload,
      0x80,
      midiMessageValues.sysExEnd
    ]
  };
}

export function createSysExMessageWithBytePayload(options: Omit<Parameters<typeof createSysExMessage>[0], 'payload'> & { payloadByte: number }): SysExMessage {
  return createSysExMessage({ ...options, payload: [validateSevenBit(options.payloadByte, 'payloadByte')] });
}

export function createBLEMIDIPacket(messageOrBytes: MIDIMessage | readonly number[]): BLEMIDIPacket {
  return { bytes: 'bytes' in messageOrBytes ? [...messageOrBytes.bytes] : [...messageOrBytes] };
}

export function validateSevenBit(value: number, name: string): number {
  return validateIntegerInRange(value, name, 0, 127);
}

export function validateThreeBit(value: number, name: string): number {
  return validateIntegerInRange(value, name, 0, 7);
}

export function validateSixteenBit(value: number, name: string): number {
  return validateIntegerInRange(value, name, 0, 65535);
}

export function clampedSevenBit(value: number): number {
  return Math.max(0, Math.min(127, Math.round(value)));
}

export function clampedSevenBitFromRange(value: number, [lowerBound, upperBound]: readonly [number, number]): number {
  if (lowerBound >= upperBound) {
    return clampedSevenBit(value);
  }

  const clampedValue = Math.max(lowerBound, Math.min(upperBound, value));
  const normalized = (clampedValue - lowerBound) / (upperBound - lowerBound);
  return clampedSevenBit(normalized * 127);
}

function validateIntegerInRange(value: number, name: string, lowerBound: number, upperBound: number): number {
  if (!Number.isInteger(value) || value < lowerBound || value > upperBound) {
    throw new MIDIMessageError('invalidByte', `Invalid ${name} ${value}; expected ${lowerBound}...${upperBound}`, {
      name,
      value,
      range: [lowerBound, upperBound]
    });
  }
  return value;
}
