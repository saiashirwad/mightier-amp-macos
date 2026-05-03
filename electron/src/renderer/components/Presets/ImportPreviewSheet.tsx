import React from 'react';
import type { PresetImportPreview } from '../../../shared/storage/types';

interface ImportPreviewSheetProps {
  preview: PresetImportPreview;
  onConfirm: () => void;
  onCancel: () => void;
}

export function ImportPreviewSheet({ preview, onConfirm, onCancel }: ImportPreviewSheetProps) {
  let formatLabel = 'presets';
  if (preview.format === 'single') formatLabel = 'a single-preset JSON file';
  else if (preview.format === 'multiple') formatLabel = 'a multi-preset JSON file';
  else if (preview.format === 'localLibraryEnvelope') formatLabel = 'a local library backup';

  return (
    <div 
      data-testid="import-preview-sheet"
      style={{
        position: 'absolute',
        top: '50%',
        left: '50%',
        transform: 'translate(-50%, -50%)',
        background: '#2d333b',
        padding: 20,
        borderRadius: 8,
        border: '1px solid #444',
        boxShadow: '0 4px 12px rgba(0,0,0,0.5)',
        width: 360,
        zIndex: 100,
        color: '#fff'
      }}
    >
      <h3 style={{ margin: '0 0 16px 0' }}>Preview Import</h3>
      <div style={{ color: '#aaa', marginBottom: 16 }}>
        Import {preview.presetCount} preset{preview.presetCount === 1 ? '' : 's'} from {formatLabel}.
      </div>
      
      <div style={{ maxHeight: 160, overflowY: 'auto', background: '#1e2128', padding: 8, borderRadius: 4, marginBottom: 16 }}>
        {preview.displayNames.map((name, i) => (
          <div key={i} style={{ padding: '4px 0', borderBottom: '1px solid #333' }}>
            {name}
          </div>
        ))}
      </div>

      <div style={{ display: 'flex', justifyContent: 'flex-end', gap: 8 }}>
        <button 
          data-testid="import-cancel-button"
          onClick={onCancel}
          style={{ padding: '6px 12px', background: 'transparent', color: '#fff', border: '1px solid #555', borderRadius: 4, cursor: 'pointer' }}
        >
          Cancel
        </button>
        <button 
          data-testid="import-confirm-button"
          onClick={onConfirm}
          style={{ padding: '6px 12px', background: '#3b82f6', color: '#fff', border: 'none', borderRadius: 4, cursor: 'pointer' }}
        >
          Import
        </button>
      </div>
    </div>
  );
}
