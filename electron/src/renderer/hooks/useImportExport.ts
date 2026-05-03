import { useState, useCallback } from 'react';
import type { PresetImportPreview } from '../../shared/storage/types';

export function useImportExport(onImportComplete?: () => void) {
  const [importPreview, setImportPreview] = useState<PresetImportPreview | null>(null);
  const [importErrorMessage, setImportErrorMessage] = useState<string | null>(null);
  const [exportErrorMessage, setExportErrorMessage] = useState<string | null>(null);
  const [statusMessage, setStatusMessage] = useState<string | null>(null);

  const beginImport = useCallback(async () => {
    try {
      setImportErrorMessage(null);
      const preview = await window.mightier.storage.previewImport();
      if (preview) {
        setImportPreview(preview);
      }
    } catch (err: any) {
      if (err.message && err.message.includes('user cancelled')) {
        return;
      }
      setImportErrorMessage(`Could not import presets: ${err.message}`);
    }
  }, []);

  const confirmImport = useCallback(async () => {
    if (!importPreview) return;
    try {
      const result = await window.mightier.storage.importPreview(importPreview);
      setStatusMessage(`Imported ${result.imported.length} preset${result.imported.length === 1 ? '' : 's'}.`);
      setImportPreview(null);
      if (onImportComplete) {
        onImportComplete();
      }
    } catch (err: any) {
      setImportErrorMessage(`Could not save imported presets: ${err.message}`);
    }
  }, [importPreview, onImportComplete]);

  const cancelImport = useCallback(() => {
    setImportPreview(null);
  }, []);

  const exportSelected = useCallback(async (presetId: string, displayName: string) => {
    try {
      setExportErrorMessage(null);
      const result = await window.mightier.storage.exportPresets([presetId]);
      if (result) {
        setStatusMessage(`Exported ${displayName}.`);
      }
    } catch (err: any) {
      setExportErrorMessage(`Could not export preset: ${err.message}`);
    }
  }, []);

  const exportAll = useCallback(async (presetIds: string[]) => {
    if (presetIds.length === 0) {
      setExportErrorMessage('There are no local presets to export.');
      return;
    }
    try {
      setExportErrorMessage(null);
      const result = await window.mightier.storage.exportPresets(presetIds);
      if (result) {
        setStatusMessage(`Exported ${presetIds.length} preset${presetIds.length === 1 ? '' : 's'}.`);
      }
    } catch (err: any) {
      setExportErrorMessage(`Could not export presets: ${err.message}`);
    }
  }, []);

  const clearImportError = useCallback(() => setImportErrorMessage(null), []);
  const clearExportError = useCallback(() => setExportErrorMessage(null), []);
  const clearStatusMessage = useCallback(() => setStatusMessage(null), []);

  return {
    importPreview,
    importErrorMessage,
    exportErrorMessage,
    statusMessage,
    beginImport,
    confirmImport,
    cancelImport,
    exportSelected,
    exportAll,
    clearImportError,
    clearExportError,
    clearStatusMessage
  };
}
