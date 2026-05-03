import { dialog } from 'electron';
import { readFile } from 'node:fs/promises';
import { randomUUID } from 'node:crypto';
import { fromPresetEnvelopeJson, fromPresetJson, supportedStorageVersion, validatePreset, type Preset, type PresetEnvelopeJson, type PresetJson } from '../../shared/domain/preset';
import { importFallbackProductID, maximumImportByteCount, maximumPresetCount, type PresetImportPreview, type PresetImportResult } from '../../shared/storage/types';
import { PresetStorageService, sanitizeDisplayName } from './PresetStorageService';

export class PresetImportError extends Error {
  constructor(readonly code: string, message: string) {
    super(message);
    this.name = 'PresetImportError';
  }
}

export class PresetImportService {
  async previewImportFromDialog(): Promise<PresetImportPreview> {
    const result = await dialog.showOpenDialog({ filters: [{ name: 'JSON', extensions: ['json'] }], properties: ['openFile'] });
    if (result.canceled || result.filePaths[0] === undefined) throw new PresetImportError('userCancelled', 'Import canceled.');
    return this.previewImportFromFile(result.filePaths[0]);
  }

  async previewImportFromFile(filePath: string): Promise<PresetImportPreview> {
    const data = await readFile(filePath);
    return this.previewImport(data);
  }

  previewImport(data: Uint8Array | string): PresetImportPreview {
    const text = typeof data === 'string' ? data : Buffer.from(data).toString('utf8');
    if (Buffer.byteLength(text) > maximumImportByteCount) throw new PresetImportError('importTooLarge', 'The selected file is too large.');
    let root: unknown;
    try {
      root = JSON.parse(text) as unknown;
    } catch {
      throw new PresetImportError('invalidJSON', 'The selected file is not valid JSON.');
    }
    if (!isRecord(root)) throw new PresetImportError('unsupportedFormat', 'Expected a top-level JSON object.');
    if (typeof root.type === 'string') return this.previewWrapper(root);
    if ('Version' in root || 'Categories' in root) return this.previewEnvelope(root as unknown as PresetEnvelopeJson);
    if (root.version === 1 && Array.isArray(root.presets)) return this.makePreview('multiple', root.presets.map((preset) => this.decodePresetJson(preset as PresetJson)));
    throw new PresetImportError('unsupportedFormat', 'Expected preset-single, preset-multiple, Version/Categories, or version/presets.');
  }

  async insert(preview: PresetImportPreview, storageService: PresetStorageService): Promise<PresetImportResult> {
    const validatedPreview = this.validatePreview(preview);
    const imported = [];
    for (const preset of validatedPreview.presets) imported.push(await storageService.savePreset(preset));
    return { imported };
  }

  validatePreview(preview: PresetImportPreview): PresetImportPreview {
    if (!['single', 'multiple', 'localLibraryEnvelope'].includes(preview.format)) throw new PresetImportError('unsupportedFormat', 'Unknown preview format.');
    if (!Array.isArray(preview.presets)) throw new PresetImportError('missingData', 'Preview presets must be an array.');
    return this.makePreview(preview.format, preview.presets);
  }

  private previewWrapper(root: Record<string, unknown>): PresetImportPreview {
    if (root.type === 'preset-single') {
      return this.makePreview('single', [this.decodePresetJson(root.data as PresetJson)]);
    }
    if (root.type === 'preset-multiple' && Array.isArray(root.data)) {
      return this.makePreview('multiple', root.data.map((preset) => this.decodePresetJson(preset as PresetJson)));
    }
    throw new PresetImportError('unsupportedFormat', `Unknown type: ${String(root.type)}.`);
  }

  private previewEnvelope(envelopeJson: PresetEnvelopeJson): PresetImportPreview {
    if (envelopeJson.Version !== supportedStorageVersion) throw new PresetImportError('unsupportedFormat', `Storage version ${envelopeJson.Version} is not supported.`);
    const envelope = fromPresetEnvelopeJson({
      Version: envelopeJson.Version,
      Categories: envelopeJson.Categories.map((category) => ({
        ...category,
        presets: category.presets.map((preset) => ({ ...preset, product_id: preset.product_id ?? importFallbackProductID, category: preset.category ?? category.name }))
      }))
    });
    return this.makePreview('localLibraryEnvelope', envelope.categories.flatMap((category) => category.presets.map((preset) => ({ ...preset, category: preset.category ?? category.name }))));
  }

  private decodePresetJson(json: PresetJson): Preset {
    return fromPresetJson({ ...json, product_id: json.product_id ?? importFallbackProductID });
  }

  private makePreview(format: PresetImportPreview['format'], presets: Preset[]): PresetImportPreview {
    if (presets.length === 0) throw new PresetImportError('missingData', 'No presets were found.');
    if (presets.length > maximumPresetCount) throw new PresetImportError('tooManyPresets', 'The selected file contains too many presets.');
    for (const preset of presets) {
      if (preset.productID !== importFallbackProductID) throw new PresetImportError('unsupportedProduct', `Unsupported product ${preset.productID}.`);
      try { validatePreset(preset); } catch (error) { throw new PresetImportError('malformedData', String(error)); }
    }
    return { id: randomUUID(), format, presets, presetCount: presets.length, displayNames: presets.map((preset) => sanitizeDisplayName(preset.name)) };
  }
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value);
}
