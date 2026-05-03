import { useState, useCallback, useEffect } from 'react';
import type { StoredPreset, PresetLoadError } from '../../shared/storage/types';
import type { Preset } from '../../shared/domain/preset';

export function usePresetSidebar() {
  const [presets, setPresets] = useState<StoredPreset[]>([]);
  const [loadErrors, setLoadErrors] = useState<PresetLoadError[]>([]);
  const [searchText, setSearchText] = useState('');
  const [selectedPresetId, setSelectedPresetId] = useState<string | null>(null);
  
  const [statusMessage, setStatusMessage] = useState<string | null>(null);
  const [storageErrorMessage, setStorageErrorMessage] = useState<string | null>(null);

  const reload = useCallback(async () => {
    try {
      let result;
      if (searchText.trim() === '') {
        result = await window.mightier.storage.list();
      } else {
        result = await window.mightier.storage.search(searchText);
      }
      setPresets(result);
    } catch (err: any) {
      setStorageErrorMessage(`Could not load presets: ${err.message}`);
    }
  }, [searchText]);

  useEffect(() => {
    reload();
  }, [reload]);

  useEffect(() => {
    if (selectedPresetId && !presets.some(p => p.id === selectedPresetId)) {
      setSelectedPresetId(null);
    }
  }, [presets, selectedPresetId]);

  const saveCurrentPreset = useCallback(async (preset: Preset, name: string, category: string) => {
    try {
      const presetToSave = { ...preset, name };
      const saved = await window.mightier.storage.save(presetToSave);
      setStatusMessage(`Saved ${saved.displayName}.`);
      setStorageErrorMessage(null);
      setSelectedPresetId(saved.id);
      await reload();
    } catch (err: any) {
      setStorageErrorMessage(`Could not save preset: ${err.message}`);
    }
  }, [reload]);

  const deletePreset = useCallback(async (id: string) => {
    try {
      await window.mightier.storage.delete(id);
      setStatusMessage('Deleted preset.');
      setStorageErrorMessage(null);
      if (selectedPresetId === id) {
        setSelectedPresetId(null);
      }
      await reload();
    } catch (err: any) {
      setStorageErrorMessage(`Could not delete preset: ${err.message}`);
    }
  }, [reload, selectedPresetId]);

  const selectPreset = useCallback((id: string) => {
    setSelectedPresetId(id);
  }, []);

  const clearStorageError = useCallback(() => setStorageErrorMessage(null), []);
  const clearStatusMessage = useCallback(() => setStatusMessage(null), []);

  return {
    presets,
    loadErrors,
    searchText,
    setSearchText,
    selectedPresetId,
    statusMessage,
    storageErrorMessage,
    reload,
    saveCurrentPreset,
    deletePreset,
    selectPreset,
    clearStorageError,
    clearStatusMessage
  };
}
