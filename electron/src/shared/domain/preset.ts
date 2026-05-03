import { mightyAirProfile, type DeviceProfile } from './device';
import { ValidationError } from './errors';

export const presetEffectKeys = ['gate', 'efx', 'amp', 'cab', 'mod', 'delay', 'reverb'] as const;
export type PresetEffectKey = (typeof presetEffectKeys)[number];

export interface PresetEffect {
  readonly fxType: number;
  readonly enabled?: boolean;
  readonly parameters: Readonly<Record<string, number>>;
}

export interface Preset {
  readonly channel: number;
  readonly productID: string;
  readonly version: number;
  readonly name?: string;
  readonly uuid?: string;
  readonly category?: string;
  readonly effects: Readonly<Record<string, PresetEffect>>;
  readonly inactiveEffects: Readonly<Record<string, readonly PresetEffect[]>>;
}

export interface PresetCategory {
  readonly name: string;
  readonly uuid?: string;
  readonly presets: readonly Preset[];
}

export interface PresetEnvelope {
  readonly version: number;
  readonly categories: readonly PresetCategory[];
}

export interface PresetExport<T> {
  readonly type: string;
  readonly data: T;
}

export interface PresetExportJson<T> {
  type: string;
  data: T;
}

export type PresetJsonEffect = Record<string, number | boolean> & {
  fx_type: number;
  enabled?: boolean;
};

export type PresetJson = Record<string, unknown> & {
  channel: number;
  product_id: string;
  version: number;
  inactiveEffects?: Record<string, PresetJsonEffect[]>;
};

export interface PresetEnvelopeJson {
  Version: number;
  Categories: PresetCategoryJson[];
}

export interface PresetCategoryJson {
  name: string;
  uuid?: string;
  presets: PresetJson[];
}

export const supportedStorageVersion = 2;

export function fromPresetJson(json: PresetJson): Preset {
  const effects: Record<string, PresetEffect> = {};
  for (const key of presetEffectKeys) {
    const value = json[key];
    if (isPresetJsonEffect(value)) {
      effects[key] = fromPresetEffectJson(value);
    }
  }

  const inactiveEffects: Record<string, PresetEffect[]> = {};
  for (const [key, value] of Object.entries(json.inactiveEffects ?? {})) {
    inactiveEffects[key] = value.map(fromPresetEffectJson);
  }

  const preset: Preset = {
    channel: json.channel,
    productID: json.product_id,
    version: json.version,
    effects,
    inactiveEffects
  };

  return withOptionalFields(preset, {
    name: typeof json.name === 'string' ? json.name : undefined,
    uuid: typeof json.uuid === 'string' ? json.uuid : undefined,
    category: typeof json.category === 'string' ? json.category : undefined
  });
}

export function toPresetJson(preset: Preset): PresetJson {
  const json: PresetJson = stripUndefined({
    channel: preset.channel,
    product_id: preset.productID,
    version: preset.version,
    name: preset.name,
    uuid: preset.uuid,
    category: preset.category,
    inactiveEffects: mapInactiveEffectsToJson(preset.inactiveEffects)
  });

  for (const key of presetEffectKeys) {
    const effect = preset.effects[key];
    if (effect !== undefined) {
      json[key] = toPresetEffectJson(effect);
    }
  }

  return json;
}

export function fromPresetEnvelopeJson(json: PresetEnvelopeJson): PresetEnvelope {
  return {
    version: json.Version,
    categories: json.Categories.map((category) => withOptionalFields(
      {
        name: category.name,
        presets: category.presets.map(fromPresetJson)
      },
      { uuid: category.uuid }
    ))
  };
}

export function fromPresetExportJson<T>(json: PresetExportJson<T>): PresetExport<T> {
  return {
    type: json.type,
    data: json.data
  };
}

export function toPresetExportJson<T>(presetExport: PresetExport<T>): PresetExportJson<T> {
  return {
    type: presetExport.type,
    data: presetExport.data
  };
}

export function toPresetEnvelopeJson(envelope: PresetEnvelope): PresetEnvelopeJson {
  return {
    Version: envelope.version,
    Categories: envelope.categories.map((category) => withOptionalFields(
      {
        name: category.name,
        presets: category.presets.map(toPresetJson)
      },
      { uuid: category.uuid }
    ))
  };
}

export function validatePreset(preset: Preset, profile: DeviceProfile = mightyAirProfile): void {
  if (preset.channel < 0 || preset.channel >= profile.channelsCount) {
    throw new ValidationError('invalidEffectSlot', `Invalid preset channel ${preset.channel}`, { id: preset.channel });
  }

  for (const slot of profile.effectsChain) {
    if (preset.effects[slot.keyName] === undefined) {
      throw new ValidationError('invalidEffectSlot', `Missing effect ${slot.keyName}`, { id: slot.id });
    }
  }
}

export function validatePresetEnvelope(envelope: PresetEnvelope, profile: DeviceProfile = mightyAirProfile): void {
  if (envelope.version !== supportedStorageVersion) {
    throw new ValidationError('unsupportedStorageVersion', `Unsupported storage version ${envelope.version}`, { version: envelope.version });
  }
  if (envelope.categories.length === 0) {
    throw new ValidationError('emptyCategories', 'Preset envelope must include at least one category');
  }
  for (const category of envelope.categories) {
    for (const preset of category.presets) {
      validatePreset(preset, profile);
    }
  }
}

function fromPresetEffectJson(json: PresetJsonEffect): PresetEffect {
  const parameters: Record<string, number> = {};
  for (const [key, value] of Object.entries(json)) {
    if (key !== 'fx_type' && key !== 'enabled' && typeof value === 'number') {
      parameters[key] = value;
    }
  }

  const effect: PresetEffect = {
    fxType: json.fx_type,
    parameters
  };

  return withOptionalFields(effect, {
    enabled: typeof json.enabled === 'boolean' ? json.enabled : undefined
  });
}

function toPresetEffectJson(effect: PresetEffect): PresetJsonEffect {
  return stripUndefined({
    fx_type: effect.fxType,
    enabled: effect.enabled,
    ...Object.fromEntries(Object.entries(effect.parameters).sort(([left], [right]) => left.localeCompare(right)))
  }) as PresetJsonEffect;
}

function mapInactiveEffectsToJson(inactiveEffects: Preset['inactiveEffects']): Record<string, PresetJsonEffect[]> {
  return Object.fromEntries(
    Object.entries(inactiveEffects).map(([key, effects]) => [key, effects.map(toPresetEffectJson)])
  );
}

function isPresetJsonEffect(value: unknown): value is PresetJsonEffect {
  return typeof value === 'object' && value !== null && typeof (value as { fx_type?: unknown }).fx_type === 'number';
}

function stripUndefined<T extends Record<string, unknown>>(value: T): T {
  return Object.fromEntries(Object.entries(value).filter(([, entry]) => entry !== undefined)) as T;
}

function withOptionalFields<T extends object, O extends Record<string, unknown>>(base: T, optional: O): T & Partial<O> {
  return Object.assign(base, stripUndefined(optional));
}
