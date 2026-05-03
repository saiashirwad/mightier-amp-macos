import { app } from 'electron';
import { mkdir, readdir, readFile, rename, rm, writeFile } from 'node:fs/promises';
import path from 'node:path';
import { randomUUID } from 'node:crypto';
import { fromPresetJson, toPresetJson, validatePreset, type Preset } from '../../shared/domain/preset';
import {
  storageSchemaVersion,
  type JsonRecord,
  type PresetLoadError,
  type PresetLoadResult,
  type PresetStorageEnvelopeJson,
  type StoredPreset
} from '../../shared/storage/types';

export const presetStorageIDPattern = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
const envelopeKnownKeys = new Set(['schemaVersion', 'id', 'displayName', 'category', 'createdAt', 'updatedAt', 'preset']);

export class PresetStorageService {
  readonly presetsDir: string;

  constructor(options: { readonly userDataPath?: string; readonly presetsDir?: string } = {}) {
    this.presetsDir = options.presetsDir ?? path.join(options.userDataPath ?? app.getPath('userData'), 'presets');
  }

  async loadPresets(): Promise<PresetLoadResult> {
    let entries: string[];
    try {
      entries = (await readdir(this.presetsDir)).filter((entry) => entry.endsWith('.json')).sort();
    } catch {
      return { presets: [], errors: [] };
    }

    const presets: StoredPreset[] = [];
    const errors: PresetLoadError[] = [];
    for (const fileName of entries) {
      const id = path.basename(fileName, '.json');
      if (!presetStorageIDPattern.test(id)) {
        errors.push({ kind: 'invalidFileName', fileName, reason: `Skipped preset with non-UUID filename ${fileName}` });
        continue;
      }
      try {
        const envelope = JSON.parse(await readFile(path.join(this.presetsDir, fileName), 'utf8')) as PresetStorageEnvelopeJson;
        const stored = this.storedPresetFromEnvelope(envelope, id);
        validatePreset(stored.preset);
        presets.push(stored);
      } catch (error) {
        errors.push({ kind: 'corruptedFile', fileName, reason: String(error) });
      }
    }
    return { presets: presets.sort((left, right) => right.updatedAt.localeCompare(left.updatedAt)), errors };
  }

  async savePreset(preset: Preset, id?: string): Promise<StoredPreset> {
    validatePreset(preset);
    const now = new Date().toISOString();
    const resolvedID = id === undefined ? (isUUID(preset.uuid) ? preset.uuid : randomUUID()) : assertPresetStorageID(id);
    const loaded = await this.loadPresets();
    const existing = loaded.presets.find((stored) => stored.id === resolvedID);
    const displayName = uniqueDisplayName(sanitizeDisplayName(preset.name), loaded.presets.filter((stored) => stored.id !== resolvedID).map((stored) => stored.displayName));
    const stored: StoredPreset = withoutUndefined({
      id: resolvedID,
      preset,
      displayName,
      category: preset.category,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now
    }) as StoredPreset;
    const unknownFields = await this.loadEnvelopeUnknownFields(resolvedID);
    const envelope = {
      schemaVersion: storageSchemaVersion,
      id: resolvedID,
      displayName,
      ...(preset.category === undefined ? {} : { category: preset.category }),
      createdAt: stored.createdAt,
      updatedAt: stored.updatedAt,
      preset: toPresetJson(preset),
      ...unknownFields
    } as PresetStorageEnvelopeJson;
    await this.writeEnvelope(resolvedID, envelope);
    return stored;
  }

  async deletePreset(id: string): Promise<void> {
    await rm(this.filePathFor(assertPresetStorageID(id)), { force: true });
  }

  async searchPresets(query: string): Promise<StoredPreset[]> {
    const normalized = query.trim().toLocaleLowerCase();
    const { presets } = await this.loadPresets();
    if (normalized.length === 0) return presets;
    return presets.filter((stored) => [stored.displayName, stored.category, stored.preset.name].some((value) => value?.toLocaleLowerCase().includes(normalized)));
  }

  filePathFor(id: string): string {
    const safeID = assertPresetStorageID(id);
    const resolvedDirectory = path.resolve(this.presetsDir);
    const resolvedPath = path.resolve(resolvedDirectory, `${safeID}.json`);
    const relative = path.relative(resolvedDirectory, resolvedPath);
    if (relative.startsWith('..') || path.isAbsolute(relative)) {
      throw new Error(`Preset file path escaped presets directory for ${safeID}`);
    }
    return resolvedPath;
  }

  private storedPresetFromEnvelope(envelope: PresetStorageEnvelopeJson, fallbackID: string): StoredPreset {
    if (envelope.schemaVersion !== storageSchemaVersion) throw new Error(`Unsupported schemaVersion ${envelope.schemaVersion}`);
    const id = envelope.id === fallbackID ? envelope.id : fallbackID;
    const preset = fromPresetJson(envelope.preset);
    const stored = withoutUndefined({
      id,
      preset,
      displayName: envelope.displayName,
      category: envelope.category,
      createdAt: envelope.createdAt,
      updatedAt: envelope.updatedAt
    }) as StoredPreset;
    return stored;
  }

  private async loadEnvelopeUnknownFields(id: string): Promise<JsonRecord> {
    try {
      const envelope = JSON.parse(await readFile(this.filePathFor(id), 'utf8')) as JsonRecord;
      return Object.fromEntries(Object.entries(envelope).filter(([key]) => !envelopeKnownKeys.has(key))) as JsonRecord;
    } catch {
      return {};
    }
  }

  private async writeEnvelope(id: string, envelope: PresetStorageEnvelopeJson): Promise<void> {
    await mkdir(this.presetsDir, { recursive: true });
    const temporaryPath = path.join(this.presetsDir, `.${randomUUID()}.tmp`);
    await writeFile(temporaryPath, `${JSON.stringify(sortJsonObject(envelope), null, 2)}\n`, 'utf8');
    await rename(temporaryPath, this.filePathFor(id));
  }
}

export function sanitizeDisplayName(name: string | undefined): string {
  const cleaned = (name ?? 'Untitled Preset').replace(/[\u0000-\u001f\u007f/:]+/g, ' ').trim().split(/\s+/).filter(Boolean).join(' ');
  return cleaned.length === 0 ? 'Untitled Preset' : cleaned;
}

function uniqueDisplayName(baseName: string, existingNames: readonly string[]): string {
  const used = new Set(existingNames);
  if (!used.has(baseName)) return baseName;
  let suffix = 2;
  while (used.has(`${baseName} (${suffix})`)) suffix += 1;
  return `${baseName} (${suffix})`;
}

function isUUID(value: string | undefined): value is string {
  return value !== undefined && presetStorageIDPattern.test(value);
}

export function assertPresetStorageID(id: string): string {
  if (!presetStorageIDPattern.test(id)) throw new Error(`Invalid preset storage ID ${id}`);
  return id;
}

function withoutUndefined<T extends Record<string, unknown>>(value: T): T {
  return Object.fromEntries(Object.entries(value).filter(([, entry]) => entry !== undefined)) as T;
}

function sortJsonObject<T>(value: T): T {
  if (Array.isArray(value)) return value.map(sortJsonObject) as T;
  if (typeof value === 'object' && value !== null) {
    return Object.fromEntries(Object.entries(value).sort(([left], [right]) => left.localeCompare(right)).map(([key, entry]) => [key, sortJsonObject(entry)])) as T;
  }
  return value;
}
