import { mkdtemp, readFile, writeFile } from 'node:fs/promises';
import { existsSync } from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { describe, expect, it } from 'vitest';
import { fromPresetJson, toPresetJson, type PresetExport, type PresetJson } from '../../../src/shared/domain';
import { PresetStorageService } from '../../../src/main/storage/PresetStorageService';
import { PresetImportService } from '../../../src/main/storage/PresetImportService';
import { PresetExportService } from '../../../src/main/storage/PresetExportService';

const fixturesRoot = path.resolve(__dirname, '../../../fixtures/parity');

describe('PresetStorageService', () => {
  it('uses a userData presets directory and supports save/load/search/delete', async () => {
    const userDataPath = await mkdtemp(path.join(os.tmpdir(), 'mightier-storage-'));
    const service = new PresetStorageService({ userDataPath });
    const preset = fixturePreset('presets/single-valid.json');

    const saved = await service.savePreset(preset, '11111111-1111-4111-8111-111111111111');
    expect(service.presetsDir).toBe(path.join(userDataPath, 'presets'));
    expect(saved.displayName).toBe('Clean Flutter Fixture');

    const loaded = await service.loadPresets();
    expect(loaded.errors).toEqual([]);
    expect(loaded.presets).toHaveLength(1);
    expect(await service.searchPresets('clean')).toHaveLength(1);

    await service.deletePreset(saved.id);
    expect((await service.loadPresets()).presets).toEqual([]);
  });

  it('skips corrupted files and preserves unknown envelope fields on overwrite', async () => {
    const service = new PresetStorageService({ userDataPath: await mkdtemp(path.join(os.tmpdir(), 'mightier-storage-')) });
    const preset = fixturePreset('presets/single-valid.json');
    const id = '11111111-1111-4111-8111-111111111111';
    await service.savePreset(preset, id);

    const envelope = JSON.parse(await readFile(service.filePathFor(id), 'utf8')) as Record<string, unknown>;
    envelope.futureField = { nested: true };
    await writeFile(service.filePathFor(id), `${JSON.stringify(envelope, null, 2)}\n`, 'utf8');
    await writeFile(path.join(service.presetsDir, 'bad.json'), '{not json', 'utf8');

    const loaded = await service.loadPresets();
    expect(loaded.presets).toHaveLength(1);
    expect(loaded.errors[0]?.kind).toBe('invalidFileName');

    await service.savePreset({ ...preset, name: 'Updated' }, id);
    const rewritten = JSON.parse(await readFile(service.filePathFor(id), 'utf8')) as Record<string, unknown>;
    expect(rewritten.futureField).toEqual({ nested: true });
  });

  it('rejects non-UUID storage IDs before writing or deleting paths', async () => {
    const userDataPath = await mkdtemp(path.join(os.tmpdir(), 'mightier-storage-'));
    const service = new PresetStorageService({ userDataPath });
    const preset = fixturePreset('presets/single-valid.json');

    await expect(service.savePreset(preset, '../outside')).rejects.toThrow('Invalid preset storage ID');
    await expect(service.deletePreset('../outside')).rejects.toThrow('Invalid preset storage ID');
    expect(existsSync(path.join(userDataPath, 'outside.json'))).toBe(false);
  });
});

describe('PresetImportService and PresetExportService', () => {
  it('previews single, multiple, missing product fallback, and Flutter library envelopes', async () => {
    const importer = new PresetImportService();
    expect(importer.previewImport(await readFileFixture('presets/single-valid.json')).format).toBe('single');
    expect(importer.previewImport(await readFileFixture('presets/duplicate-names.json')).presetCount).toBe(2);
    expect(importer.previewImport(await readFileFixture('presets/missing-fields.json')).presets[0]?.productID).toBe('mighty_plug_air');
    expect(importer.previewImport(await readFileFixture('flutter/library-export.json')).format).toBe('localLibraryEnvelope');
  });

  it('keeps duplicate preset names but assigns unique local display names on insert', async () => {
    const importer = new PresetImportService();
    const service = new PresetStorageService({ userDataPath: await mkdtemp(path.join(os.tmpdir(), 'mightier-storage-')) });
    const preview = importer.previewImport(await readFileFixture('presets/duplicate-names.json'));

    const result = await importer.insert(preview, service);
    expect(result.imported.map((stored) => stored.preset.name)).toEqual(['Duplicate Flutter Name', 'Duplicate Flutter Name']);
    expect(result.imported.map((stored) => stored.displayName)).toEqual(['Duplicate Flutter Name', 'Duplicate Flutter Name (2)']);
  });

  it('revalidates renderer-provided previews before import', async () => {
    const importer = new PresetImportService();
    const service = new PresetStorageService({ userDataPath: await mkdtemp(path.join(os.tmpdir(), 'mightier-storage-')) });
    const preview = importer.previewImport(await readFileFixture('presets/single-valid.json'));
    const tooManyPresets = Array.from({ length: 257 }, () => preview.presets[0]!);

    await expect(importer.insert({ ...preview, presets: tooManyPresets }, service)).rejects.toThrow('too many presets');
    expect((await service.loadPresets()).presets).toHaveLength(0);
  });

  it('exports Flutter wrappers and versioned library JSON', () => {
    const exporter = new PresetExportService();
    const preset = fixturePreset('presets/single-valid.json');
    expect(exporter.exportSinglePreset(preset)).toEqual(readJson('presets/single-valid.json'));
    expect(exporter.exportMultiplePresets([preset]).type).toBe('preset-multiple');
    expect(exporter.exportFlutterLibrary([preset], '2026-05-03T00:00:00.000Z')).toEqual({
      version: 1,
      createdAt: '2026-05-03T00:00:00.000Z',
      presets: [toPresetJson(preset)]
    });
  });
});

function fixturePreset(relativePath: string) {
  return fromPresetJson(readJson<PresetExport<PresetJson>>(relativePath).data);
}

async function readFileFixture(relativePath: string): Promise<Buffer> {
  return readFile(path.join(fixturesRoot, relativePath));
}

function readJson<T>(relativePath: string): T {
  return JSON.parse(require('node:fs').readFileSync(path.join(fixturesRoot, relativePath), 'utf8')) as T;
}
