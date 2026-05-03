import { mightyAirIdentity } from '../domain/device';
import type { Preset, PresetEffect } from '../domain/preset';
import { PresetProtocolError } from './errors';
import type { PresetChannel } from './protocol';

export const presetPayloadLength = 34;
export const presetChunkPayloadBytes = 12;

export const presetDataIndexPlugAir = {
  noiseGateEnabled: 0,
  noiseGateThreshold: 1,
  noiseGateSustain: 2,
  efxEnabled: 3,
  efxType: 4,
  efxVar1: 5,
  efxVar2: 6,
  efxVar3: 7,
  ampEnabled: 8,
  ampType: 9,
  ampGain: 10,
  ampLevel: 11,
  ampBass: 12,
  ampMiddle: 13,
  ampTreble: 14,
  ampTone: 15,
  cabinetEnabled: 16,
  cabinetType: 17,
  cabinetGain: 18,
  modulationEnabled: 19,
  modulationType: 20,
  modulationRate: 21,
  modulationDepth: 22,
  modulationMix: 23,
  delayEnabled: 24,
  delayType: 25,
  delayTime: 26,
  delayFeedback: 27,
  delayMix: 28,
  reverbEnabled: 29,
  reverbType: 30,
  reverbDecay: 31,
  reverbDamp: 32,
  reverbMix: 33
} as const;

export const presetDataRangesPlugAir = {
  gateRange: [0, 2],
  efxRange: [3, 7],
  ampRange: [8, 15],
  cabinetRange: [16, 18],
  modulationRange: [19, 23],
  delayRange: [24, 28],
  reverbRange: [29, 33]
} as const;

type PresetIndex = (typeof presetDataIndexPlugAir)[keyof typeof presetDataIndexPlugAir];

export class PresetChunkAssembler {
  #totalChunks: number | undefined;
  #nextChunkIndex = 0;
  #chunks: number[][] = [];

  reset(): void {
    this.#totalChunks = undefined;
    this.#nextChunkIndex = 0;
    this.#chunks = [];
  }

  append(chunk: readonly number[]): number[] | undefined {
    if (chunk.length !== presetChunkPayloadBytes + 1) {
      throw new PresetProtocolError('invalidChunkLength', `Invalid preset chunk length ${chunk.length}`, { length: chunk.length });
    }

    const header = chunk[0];
    if (header === undefined) {
      throw new PresetProtocolError('invalidChunkLength', 'Missing preset chunk header', { length: chunk.length });
    }
    const receivedTotal = (header & 0xf0) >> 4;
    const current = header & 0x0f;
    if (receivedTotal <= 0 || current >= receivedTotal) {
      throw new PresetProtocolError('invalidChunkHeader', `Invalid preset chunk header ${header}`, { header });
    }

    if (this.#totalChunks !== undefined && this.#totalChunks !== receivedTotal) {
      throw new PresetProtocolError('mismatchedTotal', `Mismatched preset chunk total: expected ${this.#totalChunks}, received ${receivedTotal}`, {
        expected: this.#totalChunks,
        received: receivedTotal
      });
    }
    if (current < this.#nextChunkIndex) {
      throw new PresetProtocolError('duplicateChunk', `Duplicate preset chunk ${current}`, { current });
    }
    if (current !== this.#nextChunkIndex) {
      throw new PresetProtocolError('outOfOrderChunk', `Out-of-order preset chunk: expected ${this.#nextChunkIndex}, received ${current}`, {
        expected: this.#nextChunkIndex,
        received: current
      });
    }

    this.#totalChunks = receivedTotal;
    this.#chunks.push([...chunk.slice(1)]);
    this.#nextChunkIndex += 1;

    if (this.#nextChunkIndex !== receivedTotal) {
      return undefined;
    }

    const data = this.#chunks.flat();
    this.reset();
    return data;
  }

  finish(): number[] | undefined {
    if (this.#totalChunks === undefined) {
      return undefined;
    }
    if (this.#nextChunkIndex !== this.#totalChunks) {
      throw new PresetProtocolError('missingChunk', `Missing preset chunk ${this.#nextChunkIndex}`, { index: this.#nextChunkIndex });
    }
    return this.#chunks.flat();
  }
}

export function parsePresetBinary(
  data: readonly number[],
  channel: PresetChannel,
  productID = mightyAirIdentity.productStringID,
  version = 1
): Preset {
  if (data.length < presetPayloadLength) {
    throw new PresetProtocolError('truncatedPresetData', `Truncated preset data: expected at least ${presetPayloadLength}, received ${data.length}`, {
      expectedAtLeast: presetPayloadLength,
      received: data.length
    });
  }

  const payload = data.slice(0, presetPayloadLength);
  validateSevenBitPayload(payload);

  return {
    channel: channel.rawValue,
    productID,
    version,
    effects: {
      gate: effect(0, enabled(payload, presetDataIndexPlugAir.noiseGateEnabled), {
        threshold: value(payload, presetDataIndexPlugAir.noiseGateThreshold),
        sustain: value(payload, presetDataIndexPlugAir.noiseGateSustain)
      }),
      efx: effect(intValue(payload, presetDataIndexPlugAir.efxType), enabled(payload, presetDataIndexPlugAir.efxEnabled), {
        var1: value(payload, presetDataIndexPlugAir.efxVar1),
        var2: value(payload, presetDataIndexPlugAir.efxVar2),
        var3: value(payload, presetDataIndexPlugAir.efxVar3)
      }),
      amp: effect(intValue(payload, presetDataIndexPlugAir.ampType), enabled(payload, presetDataIndexPlugAir.ampEnabled), {
        gain: value(payload, presetDataIndexPlugAir.ampGain),
        level: value(payload, presetDataIndexPlugAir.ampLevel),
        bass: value(payload, presetDataIndexPlugAir.ampBass),
        middle: value(payload, presetDataIndexPlugAir.ampMiddle),
        treble: value(payload, presetDataIndexPlugAir.ampTreble),
        tone: value(payload, presetDataIndexPlugAir.ampTone)
      }),
      cab: effect(intValue(payload, presetDataIndexPlugAir.cabinetType), enabled(payload, presetDataIndexPlugAir.cabinetEnabled), {
        gain: value(payload, presetDataIndexPlugAir.cabinetGain)
      }),
      mod: effect(intValue(payload, presetDataIndexPlugAir.modulationType), enabled(payload, presetDataIndexPlugAir.modulationEnabled), {
        rate: value(payload, presetDataIndexPlugAir.modulationRate),
        depth: value(payload, presetDataIndexPlugAir.modulationDepth),
        mix: value(payload, presetDataIndexPlugAir.modulationMix)
      }),
      delay: effect(intValue(payload, presetDataIndexPlugAir.delayType), enabled(payload, presetDataIndexPlugAir.delayEnabled), {
        time: value(payload, presetDataIndexPlugAir.delayTime),
        feedback: value(payload, presetDataIndexPlugAir.delayFeedback),
        mix: value(payload, presetDataIndexPlugAir.delayMix)
      }),
      reverb: effect(intValue(payload, presetDataIndexPlugAir.reverbType), enabled(payload, presetDataIndexPlugAir.reverbEnabled), {
        decay: value(payload, presetDataIndexPlugAir.reverbDecay),
        damp: value(payload, presetDataIndexPlugAir.reverbDamp),
        mix: value(payload, presetDataIndexPlugAir.reverbMix)
      })
    },
    inactiveEffects: {}
  };
}

export function encodePresetBinary(preset: Preset): number[] {
  const payload = Array.from({ length: presetPayloadLength }, () => 0);

  writeEnabledEffect(preset, 'gate', payload, presetDataIndexPlugAir.noiseGateEnabled, undefined, {
    threshold: presetDataIndexPlugAir.noiseGateThreshold,
    sustain: presetDataIndexPlugAir.noiseGateSustain
  });
  writeEnabledEffect(preset, 'efx', payload, presetDataIndexPlugAir.efxEnabled, presetDataIndexPlugAir.efxType, {
    var1: presetDataIndexPlugAir.efxVar1,
    var2: presetDataIndexPlugAir.efxVar2,
    var3: presetDataIndexPlugAir.efxVar3
  });
  writeEnabledEffect(preset, 'amp', payload, presetDataIndexPlugAir.ampEnabled, presetDataIndexPlugAir.ampType, {
    gain: presetDataIndexPlugAir.ampGain,
    level: presetDataIndexPlugAir.ampLevel,
    bass: presetDataIndexPlugAir.ampBass,
    middle: presetDataIndexPlugAir.ampMiddle,
    treble: presetDataIndexPlugAir.ampTreble,
    tone: presetDataIndexPlugAir.ampTone
  });
  writeEnabledEffect(preset, 'cab', payload, presetDataIndexPlugAir.cabinetEnabled, presetDataIndexPlugAir.cabinetType, {
    gain: presetDataIndexPlugAir.cabinetGain
  });
  writeEnabledEffect(preset, 'mod', payload, presetDataIndexPlugAir.modulationEnabled, presetDataIndexPlugAir.modulationType, {
    rate: presetDataIndexPlugAir.modulationRate,
    depth: presetDataIndexPlugAir.modulationDepth,
    mix: presetDataIndexPlugAir.modulationMix
  });
  writeEnabledEffect(preset, 'delay', payload, presetDataIndexPlugAir.delayEnabled, presetDataIndexPlugAir.delayType, {
    time: presetDataIndexPlugAir.delayTime,
    feedback: presetDataIndexPlugAir.delayFeedback,
    mix: presetDataIndexPlugAir.delayMix
  });
  writeEnabledEffect(preset, 'reverb', payload, presetDataIndexPlugAir.reverbEnabled, presetDataIndexPlugAir.reverbType, {
    decay: presetDataIndexPlugAir.reverbDecay,
    damp: presetDataIndexPlugAir.reverbDamp,
    mix: presetDataIndexPlugAir.reverbMix
  });

  return payload;
}

function writeEnabledEffect(
  preset: Preset,
  key: string,
  payload: number[],
  enabledIndex: PresetIndex,
  typeIndex: PresetIndex | undefined,
  parameters: Record<string, PresetIndex>
): void {
  const presetEffect = preset.effects[key];
  if (presetEffect === undefined) {
    throw new PresetProtocolError('missingEffect', `Missing preset effect ${key}`, { key });
  }

  payload[enabledIndex] = presetEffect.enabled === false ? 0 : 1;
  if (typeIndex !== undefined) {
    payload[typeIndex] = sevenBit(presetEffect.fxType, typeIndex);
  }
  for (const [handle, index] of Object.entries(parameters)) {
    payload[index] = sevenBit(presetEffect.parameters[handle] ?? 0, index);
  }
}

function effect(fxType: number, enabled: boolean, parameters: Record<string, number>): PresetEffect {
  return { fxType, enabled, parameters };
}

function validateSevenBitPayload(payload: readonly number[]): void {
  for (const [index, byte] of payload.entries()) {
    if (!Number.isInteger(byte) || byte < 0 || byte > 0x7f) {
      throw new PresetProtocolError('invalidPresetByte', `Invalid preset byte ${byte} at index ${index}`, { index, value: byte });
    }
  }
}

function enabled(payload: readonly number[], index: PresetIndex): boolean {
  return payload[index] !== 0;
}

function intValue(payload: readonly number[], index: PresetIndex): number {
  return payload[index] ?? 0;
}

function value(payload: readonly number[], index: PresetIndex): number {
  return payload[index] ?? 0;
}

function sevenBit(rawValue: number, index: number): number {
  const rounded = Math.round(rawValue);
  if (!Number.isFinite(rawValue) || rounded < 0 || rounded > 127) {
    throw new PresetProtocolError('invalidPresetByte', `Invalid preset byte ${rawValue} at index ${index}`, { index, value: rawValue });
  }
  return rounded;
}
