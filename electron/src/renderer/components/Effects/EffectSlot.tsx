import * as React from 'react';
import type { EffectSlot as EffectSlotType } from '../../../shared/domain/effects';

interface EffectSlotProps {
  slot: EffectSlotType;
  index: number;
  isSelected: boolean;
  isEnabled: boolean;
  onSelect: () => void;
  onToggle: () => void;
}

export function EffectSlot({ slot, index, isSelected, isEnabled, onSelect, onToggle }: EffectSlotProps) {
  return (
    <div
      data-testid={`slot-${index}`}
      onClick={onSelect}
      style={{
        flexShrink: 0,
        width: 100,
        height: 120,
        borderRadius: 12,
        background: isSelected ? 'linear-gradient(180deg, rgba(59, 130, 246, 0.1) 0%, rgba(59, 130, 246, 0.05) 100%)' : 'rgba(255,255,255,0.03)',
        border: '1px solid',
        borderColor: isSelected ? '#3b82f6' : 'rgba(255,255,255,0.08)',
        display: 'flex',
        flexDirection: 'column',
        alignItems: 'center',
        justifyContent: 'space-between',
        padding: '16px 8px',
        cursor: 'pointer',
        transition: 'all 0.2s',
        opacity: isEnabled ? 1 : 0.4
      }}
    >
      <div style={{ fontWeight: 600, fontSize: 14, color: isSelected ? 'white' : '#93a4bd' }}>
        {slot.kind}
      </div>
      
      {slot.isSwitchable && (
        <button
          onClick={(e) => {
            e.stopPropagation();
            onToggle();
          }}
          style={{
            width: 44,
            height: 24,
            borderRadius: 12,
            background: isEnabled ? '#10b981' : 'rgba(255,255,255,0.1)',
            border: 'none',
            cursor: 'pointer',
            position: 'relative',
            transition: 'background 0.2s'
          }}
        >
          <div
            style={{
              position: 'absolute',
              top: 2,
              left: isEnabled ? 22 : 2,
              width: 20,
              height: 20,
              borderRadius: '50%',
              background: 'white',
              transition: 'left 0.2s',
              boxShadow: '0 1px 3px rgba(0,0,0,0.3)'
            }}
          />
        </button>
      )}
    </div>
  );
}
