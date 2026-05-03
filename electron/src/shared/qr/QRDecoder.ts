import { mightyAirProfile, validateQRDeviceID, type DeviceProfile } from '../domain/device';
import { fromPresetJson, validatePreset, type Preset, type PresetExport, type PresetJson } from '../domain/preset';
import { parsePresetBinary, presetPayloadLength } from '../midi/parser';

const flutterQRPresetPayloadLength = 40;

export type QRDecodedFormat =
  | { readonly kind: 'flutterBinary'; readonly deviceID: number; readonly firmwareVersion: number }
  | { readonly kind: 'presetJSON' }
  | { readonly kind: 'presetExportJSON' };

export interface QRDecodedPreset {
  readonly preset: Preset;
  readonly format: QRDecodedFormat;
}

export class QRValidationError extends Error {
  constructor(readonly code: string, message: string) {
    super(message);
    this.name = 'QRValidationError';
  }
}

export class QRDecoder {
  static readonly defaultMaximumPayloadBytes = 2_048;
  static readonly supportedFirmwareVersions = new Set([0, 1, 2]);

  readonly #profile: DeviceProfile;
  readonly #maximumPayloadBytes: number;

  constructor(options: { readonly profile?: DeviceProfile; readonly maximumPayloadBytes?: number } = {}) {
    this.#profile = options.profile ?? mightyAirProfile;
    this.#maximumPayloadBytes = options.maximumPayloadBytes ?? QRDecoder.defaultMaximumPayloadBytes;
  }

  decode(qrString: string): QRDecodedPreset {
    return this.decodePayload(this.decodeBase64Payload(qrString));
  }

  decodeBase64(base64: string): QRDecodedPreset {
    return this.decodePayload(decodeBase64Strict(base64));
  }

  decodePayload(payload: Uint8Array): QRDecodedPreset {
    this.validatePayloadSize(payload);
    if (payload[0] === 0x7b) return this.decodeJsonPayload(payload);
    return this.decodeBinaryPayload(payload);
  }

  decodeBase64Payload(qrString: string): Uint8Array {
    if (!qrString.startsWith(this.#profile.qrPrefix)) {
      const prefix = qrString.split(':').slice(0, 2).join(':');
      throw new QRValidationError('unsupportedPrefix', `Unsupported QR prefix: ${prefix}.`);
    }
    const base64 = qrString.slice(this.#profile.qrPrefix.length);
    if (base64.length > Math.ceil(this.#maximumPayloadBytes / 3) * 4) {
      throw new QRValidationError('encodedPayloadTooLarge', 'The QR payload is too large.');
    }
    const payload = decodeBase64Strict(base64);
    this.validatePayloadSize(payload);
    return payload;
  }

  validatePayloadSize(payload: Uint8Array): void {
    if (payload.byteLength > this.#maximumPayloadBytes) {
      throw new QRValidationError('payloadTooLarge', `The QR payload is too large (${payload.byteLength} bytes).`);
    }
  }

  #validatePreset(preset: Preset): void {
    if (preset.productID !== this.#profile.identity.productStringID) {
      throw new QRValidationError('wrongDeviceID', 'This QR preset targets an unsupported product.');
    }
    try {
      validatePreset(preset, this.#profile);
    } catch (error) {
      throw new QRValidationError('invalidPresetJSON', String(error));
    }
  }

  private decodeJsonPayload(payload: Uint8Array): QRDecodedPreset {
    let root: unknown;
    try {
      root = JSON.parse(Buffer.from(payload).toString('utf8')) as unknown;
    } catch (error) {
      throw new QRValidationError('invalidPresetJSON', String(error));
    }
    if (isRecord(root) && root.type === 'preset-single') {
      const preset = fromPresetJson(root.data as PresetJson);
      this.#validatePreset(preset);
      return { preset, format: { kind: 'presetExportJSON' } };
    }
    const preset = fromPresetJson(root as PresetJson);
    this.#validatePreset(preset);
    return { preset, format: { kind: 'presetJSON' } };
  }

  private decodeBinaryPayload(payload: Uint8Array): QRDecodedPreset {
    const expectedLength = 2 + flutterQRPresetPayloadLength;
    if (payload.byteLength < expectedLength) {
      throw new QRValidationError('payloadTooShort', `The QR payload is too short (${payload.byteLength} bytes).`);
    }
    if (payload.byteLength !== expectedLength) {
      throw new QRValidationError('payloadTooLarge', `The QR payload is too large (${payload.byteLength} bytes).`);
    }
    const deviceID = payload[0] ?? -1;
    const firmwareVersion = payload[1] ?? -1;
    try {
      validateQRDeviceID(this.#profile, deviceID);
    } catch {
      throw new QRValidationError('wrongDeviceID', `This QR preset targets unsupported device ID ${deviceID}.`);
    }
    if (!QRDecoder.supportedFirmwareVersions.has(firmwareVersion)) {
      throw new QRValidationError('wrongFirmwareVersion', `This QR preset targets unsupported firmware version ${firmwareVersion}.`);
    }
    try {
      const preset = parsePresetBinary([...payload.slice(2, 2 + presetPayloadLength)], { name: 'a', rawValue: 0, displayName: 'A' });
      this.#validatePreset(preset);
      return { preset, format: { kind: 'flutterBinary', deviceID, firmwareVersion } };
    } catch (error) {
      if (error instanceof QRValidationError) throw error;
      throw new QRValidationError('invalidPresetBinary', String(error));
    }
  }
}

function decodeBase64Strict(value: string): Uint8Array {
  if (!/^[A-Za-z0-9+/]*={0,2}$/.test(value) || value.length % 4 === 1) {
    throw new QRValidationError('invalidBase64', 'The QR payload is not valid base64.');
  }
  return Buffer.from(value, 'base64');
}

function isRecord(value: unknown): value is PresetExport<PresetJson> {
  return typeof value === 'object' && value !== null && !Array.isArray(value);
}
