import { readFileSync, readdirSync } from 'node:fs';
import path from 'node:path';
import { describe, expect, it } from 'vitest';
import { helperCapabilities, protocolSchema } from '../../../src/shared/protocol/schema';
import { parseProtocolLine, validateProtocolMessage } from '../../../src/shared/protocol/validation';

const fixturesDir = path.resolve(__dirname, '../../../fixtures/protocol');

const requiredFixtures = [
  'handshake-valid.json',
  'handshake-invalid-version.json',
  'malformed-line.json',
  'helper-crash.json',
  'ble-powered-off.json',
  'ble-unauthorized.json',
  'write-queue-full.json',
  'parameter-commit.json'
] as const;

describe('helper JSON-lines protocol contract', () => {
  it('defines a versioned stdout-only protocol surface', () => {
    expect(protocolSchema.protocolVersion).toBe('1.0.0');
    expect(protocolSchema.format).toBe('json-lines');
    expect(protocolSchema.stdout).toBe('protocol-only');
    expect(protocolSchema.stderr).toBe('logs-diagnostics');
    expect(helperCapabilities.diagnosticsStream).toBe('stderr');
    expect(helperCapabilities.stdoutProtocolOnly).toBe(true);
    expect(helperCapabilities.midi.rawRendererWritesAllowed).toBe(false);
    expect(helperCapabilities.midi.serviceUUID).toBe('03b80e5a-ede8-4b33-a751-6ce34ec4c700');
    expect(helperCapabilities.midi.characteristicUUID).toBe('7772e5db-3868-4112-a1a9-f2669d106bf3');
  });

  it('validates required fixtures and expected protocol failures', () => {
    const fixtureNames = readdirSync(fixturesDir);
    for (const fixture of requiredFixtures) {
      expect(fixtureNames).toContain(fixture);
    }

    for (const fixture of requiredFixtures) {
      const line = readFileSync(path.join(fixturesDir, fixture), 'utf8');
      expect(line.endsWith('\n')).toBe(true);

      const result = parseProtocolLine(line);
      if (fixture === 'handshake-invalid-version.json') {
        expect(result.ok).toBe(false);
        if (!result.ok) expect(result.error.code).toBe('PROTOCOL_VERSION_MISMATCH');
        continue;
      }

      if (fixture === 'malformed-line.json') {
        expect(result.ok).toBe(false);
        if (!result.ok) expect(result.error.code).toBe('PROTOCOL_MALFORMED_JSON');
        continue;
      }

      expect(result.ok).toBe(true);
    }
  });

  it('rejects raw MIDI renderer writes and accepts parameter commits', () => {
    const rawMidiWrite = {
      protocolVersion: '1.0.0',
      kind: 'request',
      timestamp: '2026-05-03T00:00:00.000Z',
      id: 'raw-midi-001',
      command: 'midi.write',
      payload: { bytes: [176, 79, 63] }
    };

    const parameterCommit = JSON.parse(readFileSync(path.join(fixturesDir, 'parameter-commit.json'), 'utf8')) as unknown;

    const rawResult = validateProtocolMessage(rawMidiWrite);
    expect(rawResult.ok).toBe(false);
    if (!rawResult.ok) expect(rawResult.error.code).toBe('PROTOCOL_MALFORMED_JSON');

    expect(validateProtocolMessage(parameterCommit).ok).toBe(true);
  });
});
