import React from 'react';
import type { StoredPreset } from '../../../shared/storage/types';

interface PresetListItemProps {
  preset: StoredPreset;
  isSelected: boolean;
  onSelect: () => void;
  onDelete: () => void;
}

export function PresetListItem({ preset, isSelected, onSelect, onDelete }: PresetListItemProps) {
  const dateStr = new Date(preset.updatedAt).toLocaleString(undefined, { 
    month: 'numeric', day: 'numeric', hour: 'numeric', minute: 'numeric' 
  });
  
  return (
    <div 
      data-testid={`preset-item-${preset.id}`}
      onClick={onSelect}
      style={{ 
        padding: '8px 12px', 
        cursor: 'pointer', 
        background: isSelected ? 'rgba(255,255,255,0.1)' : 'transparent',
        borderBottom: '1px solid rgba(255,255,255,0.05)',
        display: 'flex',
        justifyContent: 'space-between',
        alignItems: 'center'
      }}
    >
      <div style={{ display: 'flex', flexDirection: 'column', gap: 4 }}>
        <div style={{ fontWeight: isSelected ? 600 : 400, color: 'white' }}>
          {preset.displayName}
        </div>
        <div style={{ fontSize: 12, color: '#aaa', display: 'flex', gap: 6 }}>
          <span>{preset.category || 'Uncategorized'}</span>
          <span>•</span>
          <span>{dateStr}</span>
        </div>
      </div>
      <button 
        data-testid="delete-preset-button"
        onClick={(e) => {
          e.stopPropagation();
          onDelete();
        }}
        style={{
          background: 'transparent',
          border: 'none',
          color: '#ef4444',
          cursor: 'pointer',
          padding: 4
        }}
      >
        🗑️
      </button>
    </div>
  );
}
