import { readFile } from 'node:fs/promises';
import { QRDecoder, QRValidationError, type QRDecodedPreset } from './QRDecoder';

export class QRImageImporter {
  static readonly defaultMaximumImageBytes = 10 * 1_024 * 1_024;

  readonly #decoder: QRDecoder;
  readonly #maximumImageBytes: number;

  constructor(options: { readonly decoder?: QRDecoder; readonly maximumImageBytes?: number } = {}) {
    this.#decoder = options.decoder ?? new QRDecoder();
    this.#maximumImageBytes = options.maximumImageBytes ?? QRImageImporter.defaultMaximumImageBytes;
  }

  async importPresetFromFile(filePath: string): Promise<QRDecodedPreset> {
    const data = await readFile(filePath);
    return this.importPresetFromImageData(data);
  }

  importPresetFromImageData(data: Uint8Array): QRDecodedPreset {
    if (data.byteLength > this.#maximumImageBytes) {
      throw new QRValidationError('payloadTooLarge', `The QR image is too large (${data.byteLength} bytes).`);
    }
    const text = Buffer.from(data).toString('utf8');
    const matches = text.match(/nux:\/\/MightyAmp:[A-Za-z0-9+/=]+/g) ?? [];
    if (matches.length === 0) throw new QRValidationError('noQRCodeFound', 'No QR code was found in the image.');
    if (matches.length > 1) throw new QRValidationError('multipleQRCodesFound', `Found ${matches.length} QR codes.`);
    const onlyMatch = matches[0];
    if (onlyMatch === undefined) throw new QRValidationError('noQRCodeFound', 'No QR code was found in the image.');
    return this.#decoder.decode(onlyMatch);
  }
}
