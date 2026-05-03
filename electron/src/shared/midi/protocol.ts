import { MIGHTY_AIR_CHANNEL_CHANGE_CC } from '../domain/device';
import { PresetProtocolError } from './errors';
import { createCCMessage, createSysExMessageWithBytePayload, deviceMessageID, type CCMessage, type SysExMessage } from './packets';

export const presetChannels = ['a', 'b', 'c', 'd'] as const;
export type PresetChannelName = (typeof presetChannels)[number];

export interface PresetChannel {
  readonly name: PresetChannelName;
  readonly rawValue: number;
  readonly displayName: string;
}

export interface PresetSaveConfirmation {
  readonly channel: PresetChannel;
  readonly token: bigint;
}

export class PresetConfirmationState {
  #pending: PresetSaveConfirmation | undefined;
  #nextToken: bigint;

  constructor(nextToken: bigint = 1n) {
    this.#nextToken = nextToken;
  }

  prepareOverwrite(channel: PresetChannel): PresetSaveConfirmation {
    const confirmation = { channel, token: this.#nextToken };
    this.#nextToken += 1n;
    this.#pending = confirmation;
    return confirmation;
  }

  consume(confirmation: PresetSaveConfirmation, channel: PresetChannel): void {
    if (this.#pending === undefined) {
      throw new PresetProtocolError('confirmationRequired', 'Preset save confirmation required');
    }
    if (!sameConfirmation(this.#pending, confirmation)) {
      throw new PresetProtocolError('confirmationAlreadyConsumed', 'Preset save confirmation already consumed');
    }
    if (this.#pending.channel.rawValue !== channel.rawValue) {
      throw new PresetProtocolError('confirmationChannelMismatch', `Preset save confirmation channel mismatch: expected ${this.#pending.channel.rawValue}, received ${channel.rawValue}`, {
        expected: this.#pending.channel,
        received: channel
      });
    }
    this.#pending = undefined;
  }
}

export const mightyAirV1Channels: readonly PresetChannel[] = [
  { name: 'a', rawValue: 0, displayName: 'A' },
  { name: 'b', rawValue: 1, displayName: 'B' },
  { name: 'c', rawValue: 2, displayName: 'C' },
  { name: 'd', rawValue: 3, displayName: 'D' }
];

export const flutterCompatibilityChannelCount = 7;

export function presetChannelFromMightyAirV1RawValue(rawValue: number): PresetChannel {
  const channel = mightyAirV1Channels.find((candidate) => candidate.rawValue === rawValue);
  if (channel === undefined) {
    throw new PresetProtocolError('invalidChannel', `Invalid Mighty Air v1 channel ${rawValue}`, { rawValue });
  }
  return channel;
}

export function requestPresetDump(channel: PresetChannel): SysExMessage {
  return createSysExMessageWithBytePayload({ deviceMessageID: deviceMessageID.requestPreset, payloadByte: channel.rawValue });
}

export function selectChannel(channel: PresetChannel): CCMessage {
  return createCCMessage(MIGHTY_AIR_CHANNEL_CHANGE_CC, channel.rawValue);
}

export function saveCurrentPresetCommand(
  channel: PresetChannel,
  confirmation: PresetSaveConfirmation,
  state: PresetConfirmationState
): CCMessage {
  state.consume(confirmation, channel);
  return createCCMessage(127, 0x7e);
}

function sameConfirmation(left: PresetSaveConfirmation, right: PresetSaveConfirmation): boolean {
  return left.token === right.token && left.channel.rawValue === right.channel.rawValue;
}
