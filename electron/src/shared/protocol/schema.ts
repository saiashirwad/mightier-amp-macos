import { PROTOCOL_VERSION, type CommandType, type ErrorCode, type EventType, type HelperCapabilities } from './types';

export const protocolVersion = PROTOCOL_VERSION;

export const commandTypes = [
  'scan.start',
  'scan.stop',
  'connect',
  'disconnect',
  'parameter.commit',
  'channel.select',
  'preset.read',
  'preset.write',
  'request.cancel',
  'helper.shutdown'
] as const satisfies readonly CommandType[];

export const eventTypes = [
  'scan.result',
  'connection.state',
  'midi.inbound',
  'device.profile',
  'helper.health'
] as const satisfies readonly EventType[];

export const errorCodes = [
  'PROTOCOL_VERSION_MISMATCH',
  'PROTOCOL_MALFORMED_JSON',
  'BLE_POWERED_OFF',
  'BLE_UNAUTHORIZED',
  'BLE_DEVICE_NOT_FOUND',
  'BLE_CONNECTION_FAILED',
  'BLE_WRITE_FAILED',
  'MIDI_QUEUE_FULL',
  'HELPER_CRASHED',
  'HELPER_RESTART_EXHAUSTED',
  'REQUEST_CANCELLED',
  'REQUEST_TIMEOUT',
  'HELPER_SHUTTING_DOWN'
] as const satisfies readonly ErrorCode[];

export const helperCapabilities: HelperCapabilities = {
  commands: [...commandTypes],
  events: [...eventTypes],
  cancellation: true,
  timeouts: true,
  stdoutProtocolOnly: true,
  diagnosticsStream: 'stderr',
  crashRestart: {
    maxAttempts: 3,
    backoffMs: 500,
    emitsHealthEvents: true
  },
  midi: {
    rawRendererWritesAllowed: false,
    serviceUUID: '03b80e5a-ede8-4b33-a751-6ce34ec4c700',
    characteristicUUID: '7772e5db-3868-4112-a1a9-f2669d106bf3'
  }
};

export const protocolSchema = {
  protocolVersion,
  format: 'json-lines',
  lineDelimiter: '\n',
  stdout: 'protocol-only',
  stderr: 'logs-diagnostics',
  commands: commandTypes,
  events: eventTypes,
  errors: errorCodes,
  capabilities: helperCapabilities
} as const;
