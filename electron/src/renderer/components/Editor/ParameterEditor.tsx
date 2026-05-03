import * as React from 'react';
import type { EffectDefinition, EffectParameter } from '../../../shared/domain/effects';
import { useParameters } from '../../hooks/useParameters';

interface ParameterEditorProps {
  effect: EffectDefinition;
}

export function ParameterEditor({ effect }: ParameterEditorProps) {
  const { getValue, setValue, commitValue } = useParameters();

  return (
    <div className="status-card" style={{ marginTop: 24 }}>
      <div className="eyebrow">{effect.name} Parameters</div>
      
      {effect.parameters.length === 0 ? (
        <div style={{ color: '#93a4bd', marginTop: 16 }}>No parameters available</div>
      ) : (
        <div style={{ display: 'flex', flexDirection: 'column', gap: 24, marginTop: 24 }}>
          {effect.parameters.map(param => (
            <ParameterSlider
              key={param.handle}
              slotId={effect.slotID}
              effectId={effect.id}
              parameter={param}
              value={getValue(effect.slotID, effect.id, param.handle, param.defaultValue)}
              onChange={(val) => setValue(effect.slotID, effect.id, param.handle, val)}
              onCommit={(val) => commitValue(effect.slotID, param.handle, val)}
            />
          ))}
        </div>
      )}
    </div>
  );
}

interface ParameterSliderProps {
  slotId: number;
  effectId: number;
  parameter: EffectParameter;
  value: number;
  onChange: (value: number) => void;
  onCommit: (value: number) => void;
}

function ParameterSlider({ parameter, value, onChange, onCommit }: ParameterSliderProps) {
  const [localValue, setLocalValue] = React.useState(value);

  // Sync prop changes that didn't originate from this component
  React.useEffect(() => {
    setLocalValue(value);
  }, [value]);

  const handleChange = (e: React.ChangeEvent<HTMLInputElement>) => {
    const val = Number(e.target.value);
    setLocalValue(val);
    onChange(val);
  };

  const handlePointerUp = () => {
    onCommit(localValue);
  };

  return (
    <div>
      <div style={{ display: 'flex', justifyContent: 'space-between', marginBottom: 8 }}>
        <span style={{ fontWeight: 500, color: '#e2e8f0' }}>{parameter.displayName}</span>
        <span style={{ color: '#94a3b8', fontVariantNumeric: 'tabular-nums' }}>{localValue}</span>
      </div>
      <input
        type="range"
        data-testid={`parameter-${parameter.handle}-slider`}
        min={parameter.minimumValue}
        max={parameter.maximumValue}
        value={localValue}
        onChange={handleChange}
        onMouseUp={handlePointerUp}
        onTouchEnd={handlePointerUp}
        style={{
          width: '100%',
          accentColor: '#3b82f6',
          cursor: 'pointer'
        }}
      />
    </div>
  );
}
