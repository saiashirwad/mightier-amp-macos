export const PROTOCOL_VERSION = '1.0.0' as const;

export type ProtocolVersion = typeof PROTOCOL_VERSION;
export type ProtocolLine = `${string}\n`;

export type MessageKind = 'handshake' | 'request' | 'response' | 'event';

export type CommandType =
  | 'scan.start'
  | 'scan.stop'
  | 'connect'
  | 'disconnect'
  | 'parameter.commit'
  | 'channel.select'
  | 'preset.read'
  | 'preset.write'
  | 'request.cancel'
  | 'helper.shutdown';

export type EventType =
  | 'scan.result'
  | 'connection.state'
  | 'midi.inbound'
  | 'device.profile'
  | 'helper.health';

export type ErrorCode =
  | 'PROTOCOL_VERSION_MISMATCH'
  | 'PROTOCOL_MALFORMED_JSON'
  | 'BLE_POWERED_OFF'
  | 'BLE_UNAUTHORIZED'
  | 'BLE_DEVICE_NOT_FOUND'
  | 'BLE_CONNECTION_FAILED'
  | 'BLE_WRITE_FAILED'
  | 'MIDI_QUEUE_FULL'
  | 'HELPER_CRASHED'
  | 'HELPER_RESTART_EXHAUSTED'
  | 'REQUEST_CANCELLED'
  | 'REQUEST_TIMEOUT'
  | 'HELPER_SHUTTING_DOWN';

export type ChannelID = 'A' | 'B' | 'C' | 'D';
export type ConnectionState =
  | 'poweredOn'
  | 'poweredOff'
  | 'unauthorized'
  | 'unsupported'
  | 'resetting'
  | 'scanning'
  | 'connecting'
  | 'discovering'
  | 'connected'
  | 'disconnected';

export type HelperHealthStatus = 'ready' | 'degraded' | 'crashed' | 'restarting' | 'restartExhausted' | 'shuttingDown';

export interface ProtocolErrorEnvelope {
  code: ErrorCode;
  message: string;
  retryable: boolean;
  details?: Record<string, unknown>;
}

export interface ProtocolMetadata {
  timeoutMs?: number;
  cancellationId?: string;
}

export interface BaseProtocolMessage {
  protocolVersion: ProtocolVersion;
  kind: MessageKind;
  timestamp: string;
}

export interface HelperCapabilities {
  commands: CommandType[];
  events: EventType[];
  cancellation: true;
  timeouts: true;
  stdoutProtocolOnly: true;
  diagnosticsStream: 'stderr';
  crashRestart: {
    maxAttempts: number;
    backoffMs: number;
    emitsHealthEvents: true;
  };
  midi: {
    rawRendererWritesAllowed: false;
    serviceUUID: '03b80e5a-ede8-4b33-a751-6ce34ec4c700';
    characteristicUUID: '7772e5db-3868-4112-a1a9-f2669d106bf3';
  };
}

export interface HandshakeMessage extends BaseProtocolMessage {
  kind: 'handshake';
  role: 'client' | 'helper';
  id: string;
  supportedProtocolVersions: ProtocolVersion[];
  selectedProtocolVersion?: ProtocolVersion;
  capabilities?: HelperCapabilities;
}

export interface DeviceRef {
  id: string;
  name: string;
}

export interface PresetDocument {
  schemaVersion: 1;
  name?: string;
  channel?: ChannelID;
  slots: Array<{
    slot: number;
    effectId?: number;
    enabled?: boolean;
    parameters: Record<string, number>;
  }>;
}

export type CommandPayloadByType = {
  'scan.start': { allowDuplicates?: boolean; scanTimeoutMs?: number };
  'scan.stop': Record<string, never>;
  connect: { deviceId: string; connectionTimeoutMs?: number };
  disconnect: { reason?: string };
  'parameter.commit': { slot: number; parameter: string; value: number };
  'channel.select': { channel: ChannelID };
  'preset.read': { channel?: ChannelID };
  'preset.write': { preset: PresetDocument; targetChannel?: ChannelID };
  'request.cancel': { targetRequestId: string; reason?: string };
  'helper.shutdown': { reason?: string; gracePeriodMs?: number };
};

export type RequestMessage<T extends CommandType = CommandType> = BaseProtocolMessage & {
  kind: 'request';
  id: string;
  command: T;
  metadata?: ProtocolMetadata;
  payload: CommandPayloadByType[T];
};

export interface ResponseMessage<TPayload = unknown> extends BaseProtocolMessage {
  kind: 'response';
  id: string;
  ok: boolean;
  command: CommandType;
  payload?: TPayload;
  error?: ProtocolErrorEnvelope;
}

export type EventPayloadByType = {
  'scan.result': DeviceRef & { rssi: number; serviceUUIDs: string[]; isConnectable?: boolean };
  'connection.state': { state: ConnectionState; message: string; device?: DeviceRef };
  'midi.inbound': { deviceId: string; bytes: number[]; receivedAt: string };
  'device.profile': {
    deviceId: string;
    productName: string;
    productStringId: string;
    vendorId: number;
    productVid: number;
    firmwareByte?: number;
    channels: number;
    effectsChainLength: number;
    midiServiceUUID: string;
    midiCharacteristicUUID: string;
  };
  'helper.health': {
    status: HelperHealthStatus;
    message: string;
    pid?: number;
    restartAttempt?: number;
    error?: ProtocolErrorEnvelope;
  };
};

export type EventMessage<T extends EventType = EventType> = BaseProtocolMessage & {
  kind: 'event';
  event: T;
  id?: string;
  payload: EventPayloadByType[T];
};

export type ProtocolMessage = HandshakeMessage | RequestMessage | ResponseMessage | EventMessage;

export const protocolSemantics = {
  jsonLines: 'Every stdout line is exactly one UTF-8 JSON object followed by LF. Blank lines are invalid.',
  stdout: 'stdout is reserved for protocol JSON-lines only; logs, diagnostics, and debug output go to stderr.',
  handshake:
    'Client sends a handshake with supportedProtocolVersions. Helper replies with selectedProtocolVersion and capabilities before accepting requests.',
  unknownProtocolVersion:
    'If no supported version intersects with the helper version, helper returns PROTOCOL_VERSION_MISMATCH and closes the session without processing requests.',
  requestIds: 'Every request has a client-generated id. Each terminal response repeats the same id exactly once.',
  events: 'Events are server-push messages and may include an id only when correlated to a request.',
  cancellation:
    'Clients cancel cancellable work with request.cancel targeting the original request id. Helper replies REQUEST_CANCELLED for work not already completed.',
  timeouts:
    'Clients may set metadata.timeoutMs. Helper emits REQUEST_TIMEOUT when elapsed before completion and stops side effects where safe.',
  crashRestart:
    'The Electron host restarts a crashed helper with bounded backoff, emits helper.health crashed/restarting events, and reports HELPER_RESTART_EXHAUSTED when attempts are spent.',
  shutdown:
    'helper.shutdown requests graceful helper termination. Helper flushes protocol responses, emits helper.health shuttingDown, and exits without writing logs to stdout.',
  midiSafety: 'Renderer commands express domain actions only; raw MIDI byte writes from renderer are not valid protocol commands.'
} as const;
