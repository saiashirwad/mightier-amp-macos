import { useState, useCallback } from 'react';
import { mightyAirProfile } from '../../shared/domain/device';

export function useEffectsChain() {
  const [selectedSlotId, setSelectedSlotId] = useState<number>(0);
  const [slotEffects, setSlotEffects] = useState<Record<number, number>>({
    0: 0, 1: 0, 2: 0, 3: 0, 4: 0, 5: 0, 6: 0
  });
  const [slotEnabled, setSlotEnabled] = useState<Record<number, boolean>>({
    0: true, 1: true, 2: true, 3: true, 4: true, 5: true, 6: true
  });

  const slots = mightyAirProfile.effectsChain;
  const currentSlot = slots[selectedSlotId];
  const availableEffects = mightyAirProfile.effectDefinitionsBySlot[selectedSlotId] || [];
  const currentEffectId = slotEffects[selectedSlotId] ?? availableEffects[0]?.id;
  const currentEffect = availableEffects.find((e) => e.id === currentEffectId);

  const selectSlot = useCallback((id: number) => setSelectedSlotId(id), []);
  
  const selectEffect = useCallback((slotId: number, effectId: number) => {
    setSlotEffects((prev) => ({ ...prev, [slotId]: effectId }));
  }, []);

  const toggleSlot = useCallback((slotId: number) => {
    setSlotEnabled((prev) => ({ ...prev, [slotId]: !prev[slotId] }));
  }, []);

  return {
    slots,
    selectedSlotId,
    currentSlot,
    currentEffect,
    availableEffects,
    slotEffects,
    slotEnabled,
    selectSlot,
    selectEffect,
    toggleSlot
  };
}
