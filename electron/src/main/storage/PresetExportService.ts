import { dialog } from 'electron';
import { writeFile } from 'node:fs/promises';
import { toPresetJson, type Preset, type PresetJson } from '../../shared/domain/preset';
import type { FlutterLibraryExportJson, PresetExportWrapper } from '../../shared/storage/types';

export class PresetExportService {
  exportSinglePreset(preset: Preset): PresetExportWrapper<PresetJson> {
    return { type: 'preset-single', data: toPresetJson(preset) };
  }

  exportMultiplePresets(presets: readonly Preset[]): PresetExportWrapper<PresetJson[]> {
    return { type: 'preset-multiple', data: presets.map(toPresetJson) };
  }

  exportFlutterLibrary(presets: readonly Preset[], createdAt = new Date().toISOString()): FlutterLibraryExportJson {
    return { version: 1, createdAt, presets: presets.map(toPresetJson) };
  }

  async saveFlutterLibraryWithDialog(presets: readonly Preset[]): Promise<string | undefined> {
    const result = await dialog.showSaveDialog({ filters: [{ name: 'JSON', extensions: ['json'] }] });
    if (result.canceled || result.filePath === undefined) return undefined;
    await writeFile(result.filePath, `${JSON.stringify(this.exportFlutterLibrary(presets), null, 2)}\n`, 'utf8');
    return result.filePath;
  }

  async savePresetWrappersWithDialog(presets: readonly Preset[]): Promise<string | undefined> {
    const result = await dialog.showSaveDialog({ filters: [{ name: 'JSON', extensions: ['json'] }] });
    if (result.canceled || result.filePath === undefined) return undefined;
    const wrapper = presets.length === 1 ? this.exportSinglePreset(presets[0]!) : this.exportMultiplePresets(presets);
    await writeFile(result.filePath, `${JSON.stringify(wrapper, null, 2)}\n`, 'utf8');
    return result.filePath;
  }
}
