import { readFile } from 'node:fs/promises';
import jpeg from 'jpeg-js';
import jsQR from 'jsqr';
import { PNG } from 'pngjs';
import { QRDecoder, QRValidationError, type QRDecodedPreset } from './QRDecoder';

export type QRPayloadDetector = (data: Uint8Array) => readonly string[];

export class QRImageImporter {
  static readonly defaultMaximumImageBytes = 10 * 1_024 * 1_024;

  readonly #decoder: QRDecoder;
  readonly #maximumImageBytes: number;
  readonly #detectPayloads: QRPayloadDetector;

  constructor(options: { readonly decoder?: QRDecoder; readonly maximumImageBytes?: number; readonly detectPayloads?: QRPayloadDetector } = {}) {
    this.#decoder = options.decoder ?? new QRDecoder();
    this.#maximumImageBytes = options.maximumImageBytes ?? QRImageImporter.defaultMaximumImageBytes;
    this.#detectPayloads = options.detectPayloads ?? detectQRCodePayloads;
  }

  async importPresetFromFile(filePath: string): Promise<QRDecodedPreset> {
    const data = await readFile(filePath);
    return this.importPresetFromImageData(data);
  }

  importPresetFromImageData(data: Uint8Array): QRDecodedPreset {
    if (data.byteLength > this.#maximumImageBytes) {
      throw new QRValidationError('payloadTooLarge', `The QR image is too large (${data.byteLength} bytes).`);
    }
    const matches = this.#detectPayloads(data);
    if (matches.length === 0) throw new QRValidationError('noQRCodeFound', 'No QR code was found in the image.');
    if (matches.length > 1) throw new QRValidationError('multipleQRCodesFound', `Found ${matches.length} QR codes.`);
    const onlyMatch = matches[0];
    if (onlyMatch === undefined) throw new QRValidationError('noQRCodeFound', 'No QR code was found in the image.');
    return this.#decoder.decode(onlyMatch);
  }
}

function detectQRCodePayloads(data: Uint8Array): readonly string[] {
  const image = decodeImage(data);
  const code = jsQR(new Uint8ClampedArray(image.data), image.width, image.height);
  return code?.data === undefined ? [] : [code.data];
}

function decodeImage(data: Uint8Array): { readonly data: Uint8Array; readonly width: number; readonly height: number } {
  try {
    if (isPNG(data)) return PNG.sync.read(Buffer.from(data));
    if (isJPEG(data)) return jpeg.decode(Buffer.from(data), { useTArray: true });
  } catch {
    throw new QRValidationError('noQRCodeFound', 'No QR code was found in the image.');
  }
  throw new QRValidationError('noQRCodeFound', 'No QR code was found in the image.');
}

function isPNG(data: Uint8Array): boolean {
  return data[0] === 0x89 && data[1] === 0x50 && data[2] === 0x4e && data[3] === 0x47;
}

function isJPEG(data: Uint8Array): boolean {
  return data[0] === 0xff && data[1] === 0xd8;
}
