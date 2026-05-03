import { mightyAirProfile, type DeviceProfile } from '../domain/device';
import { toPresetJson, validatePreset, type Preset } from '../domain/preset';
import { encodePresetBinary } from '../midi/parser';

const flutterQRPresetPayloadLength = 40;

export interface GeneratedQR {
  readonly qr: string;
  readonly base64: string;
  readonly payloadBytes: number[];
}

export class QRGenerator {
  readonly #profile: DeviceProfile;
  readonly #firmwareVersion: number;

  constructor(options: { readonly profile?: DeviceProfile; readonly firmwareVersion?: number } = {}) {
    this.#profile = options.profile ?? mightyAirProfile;
    this.#firmwareVersion = options.firmwareVersion ?? 2;
  }

  generateBinary(preset: Preset): GeneratedQR {
    validatePreset(preset, this.#profile);
    const presetBytes = encodePresetBinary(preset);
    const payloadBytes = [
      this.#profile.primaryQRDeviceID,
      this.#firmwareVersion,
      ...presetBytes,
      ...Array.from({ length: Math.max(0, flutterQRPresetPayloadLength - presetBytes.length) }, () => 0)
    ];
    const base64 = Buffer.from(payloadBytes).toString('base64');
    return { qr: `${this.#profile.qrPrefix}${base64}`, base64, payloadBytes };
  }

  generateJson(preset: Preset): GeneratedQR {
    validatePreset(preset, this.#profile);
    const payloadBytes = [...Buffer.from(JSON.stringify(toPresetJson(preset)), 'utf8')];
    const base64 = Buffer.from(payloadBytes).toString('base64');
    return { qr: `${this.#profile.qrPrefix}${base64}`, base64, payloadBytes };
  }
}
