import { useState, useCallback } from 'react';
import type { Preset } from '../../shared/domain/preset';

export function useQRScan(onPresetImported: (preset: Preset) => void) {
  const [isScanOpen, setIsScanOpen] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const openScan = useCallback(() => {
    setIsScanOpen(true);
    setError(null);
  }, []);

  const closeScan = useCallback(() => {
    setIsScanOpen(false);
    setError(null);
  }, []);

  const handleDecoded = useCallback(async (qrString: string) => {
    try {
      const preset = await window.mightier.qr.decode(qrString);
      onPresetImported(preset);
      closeScan();
    } catch (e) {
      setError(e instanceof Error ? e.message : String(e));
    }
  }, [onPresetImported, closeScan]);

  return { isScanOpen, error, openScan, closeScan, handleDecoded, setError };
}
