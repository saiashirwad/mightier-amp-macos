export type MIDIMessageErrorCode = 'invalidByte' | 'emptySysExPayload';

export class MIDIMessageError extends Error {
  readonly code: MIDIMessageErrorCode;
  readonly details: Readonly<Record<string, unknown>>;

  constructor(code: MIDIMessageErrorCode, message: string, details: Readonly<Record<string, unknown>> = {}) {
    super(message);
    this.name = 'MIDIMessageError';
    this.code = code;
    this.details = details;
  }
}

export type PresetProtocolErrorCode =
  | 'invalidChannel'
  | 'invalidChunkLength'
  | 'invalidChunkHeader'
  | 'outOfOrderChunk'
  | 'duplicateChunk'
  | 'missingChunk'
  | 'mismatchedTotal'
  | 'truncatedPresetData'
  | 'invalidPresetDataLength'
  | 'invalidPresetByte'
  | 'missingEffect'
  | 'confirmationRequired'
  | 'confirmationChannelMismatch'
  | 'confirmationAlreadyConsumed';

export class PresetProtocolError extends Error {
  readonly code: PresetProtocolErrorCode;
  readonly details: Readonly<Record<string, unknown>>;

  constructor(code: PresetProtocolErrorCode, message: string, details: Readonly<Record<string, unknown>> = {}) {
    super(message);
    this.name = 'PresetProtocolError';
    this.code = code;
    this.details = details;
  }
}
