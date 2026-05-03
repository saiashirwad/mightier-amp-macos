import { useState, useCallback } from 'react';

export function useParameters() {
  const [values, setValues] = useState<Record<string, number>>({});

  const getValue = useCallback((slotId: number, effectId: number, handle: string, defaultValue: number) => {
    const key = `${slotId}-${effectId}-${handle}`;
    return values[key] ?? defaultValue;
  }, [values]);

  const setValue = useCallback((slotId: number, effectId: number, handle: string, value: number) => {
    const key = `${slotId}-${effectId}-${handle}`;
    setValues((prev) => ({ ...prev, [key]: value }));
  }, []);

  const commitValue = useCallback(async (slotId: number, parameterId: string, value: number) => {
    if (window.mightier?.parameters?.commit) {
      try {
        await window.mightier.parameters.commit(slotId, parameterId, value);
      } catch (err) {
        console.error('Failed to commit parameter', err);
      }
    }
  }, []);

  return {
    getValue,
    setValue,
    commitValue
  };
}
