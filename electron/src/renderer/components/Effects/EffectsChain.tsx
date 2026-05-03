import * as React from 'react';
import type { EffectSlot as EffectSlotType, EffectDefinition } from '../../../shared/domain/effects';
import { EffectSlot } from './EffectSlot';

interface EffectsChainProps {
  slots: readonly EffectSlotType[];
  selectedSlotId: number;
  slotEffects: Record<number, number>;
  slotEnabled: Record<number, boolean>;
  availableEffects: readonly EffectDefinition[];
  currentEffectId: number | undefined;
  onSelectSlot: (slotId: number) => void;
  onToggleSlot: (slotId: number) => void;
  onSelectEffect: (slotId: number, effectId: number) => void;
}

export function EffectsChain({
  slots,
  selectedSlotId,
  slotEffects,
  slotEnabled,
  availableEffects,
  currentEffectId,
  onSelectSlot,
  onToggleSlot,
  onSelectEffect
}: EffectsChainProps) {
  return (
    <div style={{ marginBottom: 32 }}>
      <div 
        data-testid="effects-chain"
        style={{
          display: 'flex',
          gap: 16,
          overflowX: 'auto',
          padding: '16px 4px',
          WebkitOverflowScrolling: 'touch'
        }}
      >
        {slots.map((slot, index) => (
          <EffectSlot
            key={slot.id}
            slot={slot}
            index={index}
            isSelected={selectedSlotId === slot.id}
            isEnabled={slotEnabled[slot.id] ?? true}
            onSelect={() => onSelectSlot(slot.id)}
            onToggle={() => onToggleSlot(slot.id)}
          />
        ))}
      </div>
      
      {/* Effect Type Selector for the active slot */}
      {availableEffects.length > 0 && (
        <div style={{ display: 'flex', gap: 12, marginTop: 16, flexWrap: 'wrap' }}>
          {availableEffects.map(effect => (
            <button
              key={effect.id}
              onClick={() => onSelectEffect(selectedSlotId, effect.id)}
              style={{
                padding: '8px 16px',
                borderRadius: 20,
                border: '1px solid',
                borderColor: currentEffectId === effect.id ? '#10b981' : 'rgba(255,255,255,0.1)',
                background: currentEffectId === effect.id ? 'rgba(16, 185, 129, 0.1)' : 'transparent',
                color: currentEffectId === effect.id ? '#10b981' : '#93a4bd',
                cursor: 'pointer',
                fontWeight: 500
              }}
            >
              {effect.name}
            </button>
          ))}
        </div>
      )}
    </div>
  );
}
