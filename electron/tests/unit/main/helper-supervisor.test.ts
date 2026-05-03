import { EventEmitter } from 'node:events';
import { Writable } from 'node:stream';
import { describe, expect, it, vi } from 'vitest';
import { HelperSupervisor, mapProtocolError, type HelperChildProcess, type HelperReadable, type HelperWritable } from '../../../src/main/helperSupervisor';
import { helperCapabilities, protocolVersion } from '../../../src/shared/protocol/schema';
import type { ProtocolMessage, ResponseMessage } from '../../../src/shared/protocol/types';

class FakeStdin extends Writable implements HelperWritable {
  readonly lines: string[] = [];

  override _write(chunk: Buffer | string, _encoding: BufferEncoding, callback: (error?: Error | null) => void): void {
    this.lines.push(chunk.toString());
    callback();
  }
}

class FakeReadable extends EventEmitter implements HelperReadable {
  override on(event: 'data', listener: (chunk: Buffer | string) => void): this {
    return super.on(event, listener);
  }
}

class FakeProcess extends EventEmitter implements HelperChildProcess {
  readonly pid = 1234;
  readonly stdin = new FakeStdin();
  readonly stdout = new FakeReadable();
  readonly stderr = new FakeReadable();
  killed = false;

  kill(): boolean {
    this.killed = true;
    this.emit('exit', 0, null);
    return true;
  }

  override on(event: 'exit', listener: (code: number | null, signal: NodeJS.Signals | null) => void): this;
  override on(event: 'error', listener: (error: Error) => void): this;
  override on(event: string, listener: (...args: any[]) => void): this {
    return super.on(event, listener);
  }

  emitStdout(message: ProtocolMessage): void {
    this.stdout.emit('data', `${JSON.stringify(message)}\n`);
  }
}

const fixedDate = new Date('2026-05-03T00:00:00.000Z');

describe('HelperSupervisor', () => {
  it('spawns the helper, sends a client handshake, and matches responses by request id', async () => {
    const process = new FakeProcess();
    const supervisor = createSupervisor(process, ['req-1']);
    supervisor.start();
    expect(process.stdin.lines[0]).toContain('"kind":"handshake"');

    const result = supervisor.request('scan.start', { allowDuplicates: true });
    expect(process.stdin.lines[1]).toContain('"command":"scan.start"');
    process.emitStdout(response('req-1', 'scan.start', true, { accepted: true }));

    await expect(result).resolves.toEqual({ accepted: true });
  });

  it('rejects malformed helper stdout without exposing raw messages', () => {
    const process = new FakeProcess();
    const supervisor = createSupervisor(process);
    const events: unknown[] = [];
    supervisor.on('event', (event) => events.push(event));
    supervisor.start();

    process.stdout.emit('data', '{not json}\n');

    expect(events).toHaveLength(1);
    expect(events[0]).toMatchObject({ event: 'helper.health', payload: { status: 'degraded' } });
  });

  it('maps helper protocol errors to user-safe app errors', async () => {
    const process = new FakeProcess();
    const supervisor = createSupervisor(process, ['req-1']);
    const result = supervisor.request('connect', { deviceId: 'device-1' });

    process.emitStdout(response('req-1', 'connect', false, undefined, { code: 'BLE_POWERED_OFF', message: 'CoreBluetooth powered off.', retryable: true }));

    await expect(result).rejects.toMatchObject({ code: 'BLE_POWERED_OFF', message: 'Bluetooth is turned off', retryable: true });
  });

  it('times out pending requests and sends cancellation to the helper', async () => {
    vi.useFakeTimers();
    const process = new FakeProcess();
    const supervisor = createSupervisor(process, ['req-1', 'cancel-1'], 25);
    const result = supervisor.request('scan.start', {});
    const rejection = expect(result).rejects.toMatchObject({ code: 'REQUEST_TIMEOUT' });

    await vi.advanceTimersByTimeAsync(26);

    await rejection;
    expect(process.stdin.lines.some((line) => line.includes('"command":"request.cancel"'))).toBe(true);
    vi.useRealTimers();
  });

  it('restarts crashed helpers with bounded retries and reports exhaustion', async () => {
    vi.useFakeTimers();
    const processes = [new FakeProcess(), new FakeProcess(), new FakeProcess(), new FakeProcess()];
    const spawnProcess = vi.fn(() => processes.shift() ?? new FakeProcess());
    const supervisor = new HelperSupervisor({
      helperPath: '/fake/helper',
      spawnProcess,
      now: () => fixedDate,
      createRequestId: () => 'req',
      restartBackoffMs: 1,
      maxRestartAttempts: 3
    });
    const events: unknown[] = [];
    supervisor.on('event', (event) => events.push(event));

    supervisor.start();
    for (let index = 0; index < 4; index += 1) {
      const current = spawnProcess.mock.results[index]?.value as FakeProcess;
      current.emit('exit', 1, null);
      await vi.advanceTimersByTimeAsync(index + 1);
    }

    expect(spawnProcess).toHaveBeenCalledTimes(4);
    expect(supervisor.currentState.status).toBe('restartExhausted');
    expect(events).toContainEqual(expect.objectContaining({ event: 'helper.health', payload: expect.objectContaining({ status: 'restartExhausted' }) }));
    vi.useRealTimers();
  });

  it('emits typed helper events and owns BLE state', () => {
    const process = new FakeProcess();
    const supervisor = createSupervisor(process);
    const events: unknown[] = [];
    supervisor.on('event', (event) => events.push(event));
    supervisor.start();

    process.emitStdout({
      protocolVersion,
      kind: 'event',
      timestamp: fixedDate.toISOString(),
      event: 'connection.state',
      payload: { state: 'connected', message: 'Connected.', device: { id: 'device-1', name: 'Mighty Air' } }
    });

    expect(supervisor.currentState.connectedDeviceId).toBe('device-1');
    expect(events[0]).toMatchObject({ event: 'connection.state', payload: { state: 'connected' } });
  });
});

function createSupervisor(process: FakeProcess, ids: string[] = ['req-1'], requestTimeoutMs = 1_000): HelperSupervisor {
  const nextIds = [...ids];
  return new HelperSupervisor({
    helperPath: '/fake/helper',
    spawnProcess: () => process,
    now: () => fixedDate,
    createRequestId: () => nextIds.shift() ?? 'req-fallback',
    requestTimeoutMs,
    restartBackoffMs: 1
  });
}

function response(
  id: string,
  command: ResponseMessage['command'],
  ok: boolean,
  payload?: Record<string, unknown>,
  error?: ResponseMessage['error']
): ProtocolMessage {
  return {
    protocolVersion,
    kind: 'response',
    timestamp: fixedDate.toISOString(),
    id,
    ok,
    command,
    ...(payload === undefined ? {} : { payload }),
    ...(error === undefined ? {} : { error })
  };
}

export const helperHandshake: ProtocolMessage = {
  protocolVersion,
  kind: 'handshake',
  timestamp: fixedDate.toISOString(),
  role: 'helper',
  id: 'helper-1',
  supportedProtocolVersions: [protocolVersion],
  selectedProtocolVersion: protocolVersion,
  capabilities: helperCapabilities
};

expect(mapProtocolError('HELPER_RESTART_EXHAUSTED').message).toBe('Unable to connect to helper');
