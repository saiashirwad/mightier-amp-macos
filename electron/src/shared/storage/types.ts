import type { Preset, PresetJson } from '../domain/preset';

export type JsonPrimitive = string | number | boolean | null;
export type JsonValue = JsonPrimitive | JsonValue[] | { [key: string]: JsonValue };
export type JsonRecord = Record<string, unknown>;

export const storageSchemaVersion = 1;
export const importFallbackProductID = 'mighty_plug_air';
export const maximumImportByteCount = 5_000_000;
export const maximumPresetCount = 256;

export interface StoredPreset {
  readonly id: string;
  readonly preset: Preset;
  readonly displayName: string;
  readonly category?: string;
  readonly createdAt: string;
  readonly updatedAt: string;
}

export type PresetStorageEnvelopeJson = JsonRecord & {
  schemaVersion: number;
  id: string;
  displayName: string;
  category?: string;
  createdAt: string;
  updatedAt: string;
  preset: PresetJson;
};

export interface PresetLoadError {
  readonly kind: 'corruptedFile' | 'invalidFileName';
  readonly fileName: string;
  readonly reason: string;
}

export interface PresetLoadResult {
  readonly presets: StoredPreset[];
  readonly errors: PresetLoadError[];
}

export type PresetImportFormat = 'single' | 'multiple' | 'localLibraryEnvelope';

export interface PresetImportPreview {
  readonly id: string;
  readonly format: PresetImportFormat;
  readonly presets: Preset[];
  readonly presetCount: number;
  readonly displayNames: string[];
}

export interface PresetImportResult {
  readonly imported: StoredPreset[];
}

export interface PresetExportWrapper<T> {
  readonly type: 'preset-single' | 'preset-multiple';
  readonly data: T;
}

export interface FlutterLibraryExportJson {
  readonly version: 1;
  readonly createdAt: string;
  readonly presets: PresetJson[];
}

export interface FileDialogResult<T> {
  readonly canceled: boolean;
  readonly value?: T;
}
