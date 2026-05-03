import React from 'react';
import { usePresetSidebar } from '../../hooks/usePresetSidebar';
import { useImportExport } from '../../hooks/useImportExport';
import { PresetSearchBar } from './PresetSearchBar';
import { PresetListItem } from './PresetListItem';
import { ImportPreviewSheet } from './ImportPreviewSheet';
import { ExportDialog } from './ExportDialog';

export function PresetSidebar() {
  const {
    presets,
    searchText,
    setSearchText,
    selectedPresetId,
    statusMessage: sidebarStatus,
    storageErrorMessage,
    loadErrors,
    saveCurrentPreset,
    deletePreset,
    selectPreset,
    reload,
    clearStorageError,
    clearStatusMessage: clearSidebarStatus
  } = usePresetSidebar();
  
  const {
    importPreview,
    importErrorMessage,
    exportErrorMessage,
    statusMessage: ieStatus,
    beginImport,
    confirmImport,
    cancelImport,
    exportSelected,
    exportAll,
    clearImportError,
    clearExportError,
    clearStatusMessage: clearIeStatus
  } = useImportExport(reload);

  const activeStatus = sidebarStatus || ieStatus;
  const errorMsg = storageErrorMessage || importErrorMessage || exportErrorMessage;
  
  const [saveName, setSaveName] = React.useState('');
  const [saveCategory, setSaveCategory] = React.useState('User');
  const [savePromptVisible, setSavePromptVisible] = React.useState(false);

  // Mocks preset save for the local list - real app would pass current preset domain object
  const handleSaveCurrent = () => {
    // For now we mock the preset data to save
    saveCurrentPreset({} as any, saveName, saveCategory);
    setSavePromptVisible(false);
  };

  const handleExportSelected = () => {
    if (!selectedPresetId) return;
    const preset = presets.find(p => p.id === selectedPresetId);
    if (preset) {
      exportSelected(preset.id, preset.displayName);
    }
  };

  return (
    <div data-testid="preset-sidebar" style={{ display: 'flex', flexDirection: 'column', padding: 12, gap: 12, height: '100%', background: '#252932', color: 'white' }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
        <h3 style={{ margin: 0, fontSize: 16 }}>Local Presets</h3>
        <button 
          data-testid="save-current-preset-button"
          onClick={() => setSavePromptVisible(!savePromptVisible)}
          style={{ background: 'none', border: 'none', color: '#fff', cursor: 'pointer' }}
          title="Save current preset locally"
        >
          ⬇️ Save Current
        </button>
      </div>

      {savePromptVisible && (
        <div style={{ display: 'flex', flexDirection: 'column', gap: 6 }}>
          <input 
            type="text" 
            placeholder="Preset name" 
            value={saveName} 
            onChange={e => setSaveName(e.target.value)} 
            style={{ padding: 6, borderRadius: 4, border: '1px solid #555', background: '#333', color: '#fff' }}
          />
          <input 
            type="text" 
            placeholder="Category" 
            value={saveCategory} 
            onChange={e => setSaveCategory(e.target.value)} 
            style={{ padding: 6, borderRadius: 4, border: '1px solid #555', background: '#333', color: '#fff' }}
          />
          <button onClick={handleSaveCurrent} style={{ padding: 6, cursor: 'pointer' }}>Confirm Save</button>
        </div>
      )}

      <div style={{ display: 'flex', gap: 8 }}>
        <button data-testid="import-preset-button" onClick={beginImport} style={{ flex: 1, padding: 6, cursor: 'pointer' }}>
          📥 Import
        </button>
        <button 
          data-testid="export-selected-button" 
          onClick={handleExportSelected} 
          disabled={!selectedPresetId}
          style={{ flex: 1, padding: 6, cursor: selectedPresetId ? 'pointer' : 'not-allowed', opacity: selectedPresetId ? 1 : 0.5 }}
        >
          📤 Export
        </button>
        <button 
          data-testid="export-all-button" 
          onClick={() => exportAll(presets.map(p => p.id))} 
          disabled={presets.length === 0}
          style={{ flex: 1, padding: 6, cursor: presets.length > 0 ? 'pointer' : 'not-allowed', opacity: presets.length > 0 ? 1 : 0.5 }}
        >
          📤 Export All
        </button>
      </div>

      <PresetSearchBar value={searchText} onChange={setSearchText} />

      {loadErrors.length > 0 && (
        <div style={{ color: 'orange', fontSize: 12 }}>
          {loadErrors.length} preset file could not be loaded.
        </div>
      )}

      {activeStatus && (
        <div style={{ color: '#aaa', fontSize: 12 }}>
          {activeStatus}
        </div>
      )}

      {errorMsg && (
        <div style={{ color: 'red', fontSize: 12 }}>
          {errorMsg}
        </div>
      )}

      {presets.length === 0 ? (
        <div style={{ flex: 1, display: 'flex', flexDirection: 'column', alignItems: 'center', justifyContent: 'center', color: '#aaa', gap: 8 }}>
          <div style={{ fontSize: 24 }}>🎵</div>
          <div style={{ fontWeight: 'bold' }}>{searchText ? 'No Matching Presets' : 'No Local Presets'}</div>
          <div style={{ fontSize: 12, textAlign: 'center' }}>
            {searchText ? 'Try a different preset name.' : 'Save the current amp preset to keep it on this Mac.'}
          </div>
        </div>
      ) : (
        <div data-testid="preset-list" style={{ flex: 1, overflowY: 'auto' }}>
          {presets.map(preset => (
            <PresetListItem 
              key={preset.id} 
              preset={preset} 
              isSelected={preset.id === selectedPresetId}
              onSelect={() => selectPreset(preset.id)}
              onDelete={() => deletePreset(preset.id)}
            />
          ))}
        </div>
      )}

      {importPreview && (
        <ImportPreviewSheet
          preview={importPreview}
          onConfirm={confirmImport}
          onCancel={cancelImport}
        />
      )}
    </div>
  );
}
