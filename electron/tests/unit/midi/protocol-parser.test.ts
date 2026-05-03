import { describe, expect, it } from 'vitest';
import { toPresetJson } from '../../../src/shared/domain';
import {
  PresetChunkAssembler,
  PresetConfirmationState,
  PresetProtocolError,
  encodePresetBinary,
  mightyAirV1Channels,
  parsePresetBinary,
  presetDataRangesPlugAir,
  presetPayloadLength,
  requestPresetDump,
  saveCurrentPresetCommand,
  selectChannel,
  type PresetChannel
} from '../../../src/shared/midi';

describe('Mighty Air preset protocol and binary parser', () => {
  it('creates channel select and preset dump commands', () => {
    const channelA = channelAt(0);

    expect(selectChannel(channelA).bytes).toEqual([128, 128, 176, 49, 0]);
    expect(requestPresetDump(channelA).bytes).toEqual([128, 128, 240, 0, 17, 34, 48, 0, 112, 6, 0, 128, 247]);
  });

  it('requires and consumes save confirmation before save CC command', () => {
    const channelA = channelAt(0);
    const state = new PresetConfirmationState();
    const confirmation = state.prepareOverwrite(channelA);

    expect(saveCurrentPresetCommand(channelA, confirmation, state).bytes).toEqual([128, 128, 176, 127, 126]);
    expect(() => saveCurrentPresetCommand(channelA, confirmation, state)).toThrow();
  });

  it('round-trips 34-byte preset payloads through parse and encode', () => {
    const channelB = channelAt(1);
    const payload = Array.from({ length: presetPayloadLength }, (_, index) => index % 128);
    for (const enabledIndex of [0, 3, 8, 16, 19, 24, 29]) {
      payload[enabledIndex] = enabledIndex === 0 ? 0 : 1;
    }
    const preset = parsePresetBinary(payload, channelB);

    expect(preset.channel).toBe(1);
    expect(toPresetJson(preset)).toMatchObject({
      channel: 1,
      product_id: 'mighty_plug_air',
      version: 1,
      gate: { fx_type: 0, enabled: false, threshold: 1, sustain: 2 },
      amp: { fx_type: 9, enabled: true, gain: 10, level: 11, bass: 12, middle: 13, treble: 14, tone: 15 }
    });
    expect(encodePresetBinary(preset)).toEqual(payload);
  });

  it('assembles preset chunks with total/current header nibbles', () => {
    const assembler = new PresetChunkAssembler();
    const first = [0x20, ...Array.from({ length: 12 }, (_, index) => index)];
    const second = [0x21, ...Array.from({ length: 12 }, (_, index) => index + 12)];

    expect(assembler.append(first)).toBeUndefined();
    expect(assembler.append(second)).toEqual(Array.from({ length: 24 }, (_, index) => index));
  });

  it('exposes Swift preset data ranges and structured protocol errors', () => {
    expect(presetDataRangesPlugAir).toMatchObject({
      gateRange: [0, 2],
      efxRange: [3, 7],
      ampRange: [8, 15],
      cabinetRange: [16, 18],
      modulationRange: [19, 23],
      delayRange: [24, 28],
      reverbRange: [29, 33]
    });
    expect(() => parsePresetBinary([1, 2, 3], channelAt(0))).toThrow(PresetProtocolError);
    expect(() => new PresetChunkAssembler().append([0x10])).toThrow(PresetProtocolError);
  });
});

function channelAt(index: number): PresetChannel {
  const channel = mightyAirV1Channels[index];
  if (channel === undefined) {
    throw new Error(`Missing Mighty Air channel fixture at index ${index}`);
  }
  return channel;
}
