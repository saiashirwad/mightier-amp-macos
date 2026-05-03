import * as React from 'react';
import type { Preset } from '../../../shared/domain/preset';

interface QRImageImporterProps {
  onPresetImported: (preset: Preset) => void;
  onError: (error: string) => void;
}

export function QRImageImporter({ onPresetImported, onError }: QRImageImporterProps) {
  const [isImporting, setIsImporting] = React.useState(false);

  const handleImport = async () => {
    try {
      setIsImporting(true);
      const preset = await window.mightier.qr.importImage();
      if (preset) {
        onPresetImported(preset);
      }
    } catch (e) {
      onError(e instanceof Error ? e.message : String(e));
    } finally {
      setIsImporting(false);
    }
  };

  return (
    <button
      data-testid="qr-image-import"
      onClick={handleImport}
      disabled={isImporting}
      style={{
        padding: '10px 20px',
        background: 'transparent',
        border: '1px solid rgba(255,255,255,0.2)',
        color: 'white',
        borderRadius: 8,
        cursor: isImporting ? 'default' : 'pointer',
        fontWeight: 500,
        opacity: isImporting ? 0.5 : 1
      }}
    >
      {isImporting ? 'Importing...' : 'Import from Image'}
    </button>
  );
}
