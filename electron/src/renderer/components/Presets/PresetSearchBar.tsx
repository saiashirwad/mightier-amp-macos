import * as React from 'react';

interface PresetSearchBarProps {
  value: string;
  onChange: (value: string) => void;
}

export function PresetSearchBar({ value, onChange }: PresetSearchBarProps) {
  return (
    <div style={{ marginBottom: 16 }}>
      <input
        type="text"
        placeholder="Search presets"
        value={value}
        onChange={(e) => onChange(e.target.value)}
        data-testid="preset-search"
        style={{
          width: '100%',
          padding: '8px 12px',
          background: 'rgba(0,0,0,0.2)',
          border: '1px solid rgba(255,255,255,0.1)',
          borderRadius: 8,
          color: '#fff',
          boxSizing: 'border-box'
        }}
      />
    </div>
  );
}
