import { commandTypes, errorCodes, eventTypes, protocolVersion } from './schema';
import type { ProtocolErrorEnvelope, ProtocolMessage } from './types';

export type ValidationResult<T> =
  | { ok: true; value: T }
  | { ok: false; error: ProtocolErrorEnvelope };

const commandSet = new Set<string>(commandTypes);
const eventSet = new Set<string>(eventTypes);
const errorCodeSet = new Set<string>(errorCodes);
const channelSet = new Set<string>(['A', 'B', 'C', 'D']);

export function parseProtocolLine(line: string): ValidationResult<ProtocolMessage> {
  if (!line.endsWith('\n')) {
    return malformed('Protocol lines must end with LF.');
  }

  const content = line.slice(0, -1);
  if (content.trim().length === 0) {
    return malformed('Protocol lines must contain one JSON object.');
  }

  let parsed: unknown;
  try {
    parsed = JSON.parse(content);
  } catch (error) {
    return malformed('Protocol line is not valid JSON.', { parserMessage: error instanceof Error ? error.message : String(error) });
  }

  return validateProtocolMessage(parsed);
}

export function validateProtocolMessage(value: unknown): ValidationResult<ProtocolMessage> {
  if (!isRecord(value)) {
    return malformed('Protocol message must be a JSON object.');
  }

  if (value.protocolVersion !== protocolVersion) {
    return failure('PROTOCOL_VERSION_MISMATCH', `Unsupported protocol version: ${String(value.protocolVersion)}`, false, {
      supportedProtocolVersions: [protocolVersion]
    });
  }

  if (!isIsoTimestamp(value.timestamp)) {
    return malformed('Protocol message requires an ISO timestamp.');
  }

  switch (value.kind) {
    case 'handshake':
      return validateHandshake(value);
    case 'request':
      return validateRequest(value);
    case 'response':
      return validateResponse(value);
    case 'event':
      return validateEvent(value);
    default:
      return malformed('Protocol message kind is unknown.', { kind: value.kind });
  }
}

function validateHandshake(value: Record<string, unknown>): ValidationResult<ProtocolMessage> {
  if (value.role !== 'client' && value.role !== 'helper') return malformed('Handshake role must be client or helper.');
  if (!isNonEmptyString(value.id)) return malformed('Handshake id is required.');
  if (!Array.isArray(value.supportedProtocolVersions) || !value.supportedProtocolVersions.includes(protocolVersion)) {
    return failure('PROTOCOL_VERSION_MISMATCH', 'Handshake does not include a supported protocol version.', false, {
      supportedProtocolVersions: [protocolVersion]
    });
  }
  if (value.selectedProtocolVersion !== undefined && value.selectedProtocolVersion !== protocolVersion) {
    return failure('PROTOCOL_VERSION_MISMATCH', 'Selected protocol version is unsupported.', false);
  }
  return { ok: true, value: value as unknown as ProtocolMessage };
}

function validateRequest(value: Record<string, unknown>): ValidationResult<ProtocolMessage> {
  if (!isNonEmptyString(value.id)) return malformed('Request id is required.');
  if (!isNonEmptyString(value.command) || !commandSet.has(value.command)) return malformed('Request command is unknown.');
  if (value.metadata !== undefined && !isValidMetadata(value.metadata)) return malformed('Request metadata is invalid.');
  if (!isRecord(value.payload)) return malformed('Request payload must be an object.');

  switch (value.command) {
    case 'connect':
      if (!isNonEmptyString(value.payload.deviceId)) return malformed('connect requires payload.deviceId.');
      break;
    case 'parameter.commit':
      if (!isInteger(value.payload.slot) || value.payload.slot < 0 || value.payload.slot > 6) return malformed('parameter.commit slot must be 0...6.');
      if (!isNonEmptyString(value.payload.parameter)) return malformed('parameter.commit parameter is required.');
      if (!isFiniteNumber(value.payload.value)) return malformed('parameter.commit value must be numeric.');
      break;
    case 'channel.select':
      if (!isNonEmptyString(value.payload.channel) || !channelSet.has(value.payload.channel)) return malformed('channel.select channel must be A, B, C, or D.');
      break;
    case 'preset.write':
      if (!isRecord(value.payload.preset) || value.payload.preset.schemaVersion !== 1 || !Array.isArray(value.payload.preset.slots)) {
        return malformed('preset.write requires a versioned preset document.');
      }
      break;
    case 'request.cancel':
      if (!isNonEmptyString(value.payload.targetRequestId)) return malformed('request.cancel requires targetRequestId.');
      break;
  }

  return { ok: true, value: value as unknown as ProtocolMessage };
}

function validateResponse(value: Record<string, unknown>): ValidationResult<ProtocolMessage> {
  if (!isNonEmptyString(value.id)) return malformed('Response id is required.');
  if (!isNonEmptyString(value.command) || !commandSet.has(value.command)) return malformed('Response command is unknown.');
  if (typeof value.ok !== 'boolean') return malformed('Response ok must be boolean.');
  if (value.ok === false && !isValidErrorEnvelope(value.error)) return malformed('Failed response requires a valid error envelope.');
  return { ok: true, value: value as unknown as ProtocolMessage };
}

function validateEvent(value: Record<string, unknown>): ValidationResult<ProtocolMessage> {
  if (!isNonEmptyString(value.event) || !eventSet.has(value.event)) return malformed('Event type is unknown.');
  if (!isRecord(value.payload)) return malformed('Event payload must be an object.');
  if (value.event === 'helper.health' && value.payload.error !== undefined && !isValidErrorEnvelope(value.payload.error)) {
    return malformed('helper.health error envelope is invalid.');
  }
  return { ok: true, value: value as unknown as ProtocolMessage };
}

function isValidMetadata(value: unknown): boolean {
  return isRecord(value)
    && (value.timeoutMs === undefined || (isInteger(value.timeoutMs) && value.timeoutMs > 0))
    && (value.cancellationId === undefined || isNonEmptyString(value.cancellationId));
}

function isValidErrorEnvelope(value: unknown): value is ProtocolErrorEnvelope {
  return isRecord(value)
    && isNonEmptyString(value.code)
    && errorCodeSet.has(value.code)
    && isNonEmptyString(value.message)
    && typeof value.retryable === 'boolean'
    && (value.details === undefined || isRecord(value.details));
}

function malformed(message: string, details?: Record<string, unknown>): ValidationResult<never> {
  return failure('PROTOCOL_MALFORMED_JSON', message, false, details);
}

function failure(code: ProtocolErrorEnvelope['code'], message: string, retryable: boolean, details?: Record<string, unknown>): ValidationResult<never> {
  return { ok: false, error: details === undefined ? { code, message, retryable } : { code, message, retryable, details } };
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value);
}

function isNonEmptyString(value: unknown): value is string {
  return typeof value === 'string' && value.length > 0;
}

function isInteger(value: unknown): value is number {
  return Number.isInteger(value);
}

function isFiniteNumber(value: unknown): value is number {
  return typeof value === 'number' && Number.isFinite(value);
}

function isIsoTimestamp(value: unknown): value is string {
  return isNonEmptyString(value) && !Number.isNaN(Date.parse(value));
}
