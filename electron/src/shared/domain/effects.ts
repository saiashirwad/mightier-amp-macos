export const effectSlotKinds = [
  'Gate',
  'EFX',
  'Amp',
  'Cabinet',
  'Modulation',
  'Delay',
  'Reverb',
  'Compressor',
  'EQ'
] as const;

export type EffectSlotKind = (typeof effectSlotKinds)[number];

export interface EffectSlot {
  readonly id: number;
  readonly kind: EffectSlotKind;
  readonly keyName: string;
  readonly isSwitchable: boolean;
}

export interface EffectDefinition {
  readonly id: number;
  readonly slotID: number;
  readonly name: string;
  readonly parameters: readonly EffectParameter[];
}

export interface EffectParameter {
  readonly handle: string;
  readonly displayName: string;
  readonly minimumValue: number;
  readonly maximumValue: number;
  readonly defaultValue: number;
  readonly midiCC?: number;
  readonly isMasterVolume: boolean;
  readonly range: readonly [number, number];
}

export function createEffectParameter(options: {
  handle: string;
  displayName: string;
  minimumValue?: number;
  maximumValue?: number;
  defaultValue?: number;
  midiCC?: number;
  isMasterVolume?: boolean;
}): EffectParameter {
  const parameter: EffectParameter = {
    handle: options.handle,
    displayName: options.displayName,
    minimumValue: options.minimumValue ?? 0,
    maximumValue: options.maximumValue ?? 100,
    defaultValue: options.defaultValue ?? 50,
    isMasterVolume: options.isMasterVolume ?? false,
    range: [options.minimumValue ?? 0, options.maximumValue ?? 100]
  };

  if (options.midiCC !== undefined) {
    return { ...parameter, midiCC: options.midiCC };
  }

  return parameter;
}

export function validateEffectParameterValue(parameter: EffectParameter, value: number): void {
  if (value < parameter.minimumValue || value > parameter.maximumValue) {
    throw new ValidationError('invalidParameterValue', `Invalid value ${value} for ${parameter.handle}; expected ${parameter.minimumValue}...${parameter.maximumValue}`, {
      handle: parameter.handle,
      value,
      range: parameter.range
    });
  }
}
import { ValidationError } from './errors';
