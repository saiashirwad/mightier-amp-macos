import { useState, useCallback } from 'react';
import type { Preset } from '../../shared/domain/preset';

export function useQRShare() {
  const [isShareOpen, setIsShareOpen] = useState(false);
  const [presetToShare, setPresetToShare] = useState<Preset | null>(null);

  const sharePreset = useCallback((preset: Preset) => {
    setPresetToShare(preset);
    setIsShareOpen(true);
  }, []);

  const closeShare = useCallback(() => {
    setIsShareOpen(false);
    setPresetToShare(null);
  }, []);

  return { isShareOpen, presetToShare, sharePreset, closeShare };
}
