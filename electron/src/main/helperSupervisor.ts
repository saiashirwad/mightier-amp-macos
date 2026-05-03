import { EventEmitter } from 'node:events';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { app } from 'electron';
import { ipcChannels, userSafeErrorMessages, type AppError, type MightierEventEnvelope } from '../shared/api';
import { helperCapabilities, protocolVersion } from '../shared/protocol/schema';
import { parseProtocolLine, validateProtocolMessage } from '../shared/protocol/validation';
import type {
  CommandPayloadByType,
  CommandType,
  ErrorCode,
  EventMessage,
  EventPayloadByType,
  EventType,
  HandshakeMessage,
  ProtocolErrorEnvelope,
  ProtocolMessage,
  RequestMessage,
  ResponseMessage
} from '../shared/protocol/types';

export interface HelperSupervisorOptions {
  readonly helperPath?: string;
  readonly requestTimeoutMs?: number;
  readonly maxRestartAttempts?: number;
  readonly restartBackoffMs?: number;
  readonly spawnProcess?: HelperProcessFactory;
  readonly now?: () => Date;
  readonly createRequestId?: () => string;
}

export interface HelperSupervisorState {
  readonly status: 'stopped' | 'starting' | 'ready' | 'degraded' | 'crashed' | 'restarting' | 'restartExhausted' | 'shuttingDown';
  readonly pid: number | undefined;
  readonly restartAttempt: number;
  readonly connectedDeviceId: string | undefined;
  readonly isScanning: boolean;
}

export type HelperProcessFactory = (helperPath: string) => HelperChildProcess;

export interface HelperWritable {
  write(chunk: string): boolean;
}

export interface HelperReadable {
  on(event: 'data', listener: (chunk: Buffer | string) => void): unknown;
}

export interface HelperChildProcess {
  readonly pid: number | undefined;
  readonly stdin: HelperWritable;
  readonly stdout: HelperReadable;
  readonly stderr: HelperReadable;
  kill(): boolean;
  on(event: 'exit', listener: (code: number | null, signal: NodeJS.Signals | null) => void): unknown;
  on(event: 'error', listener: (error: Error) => void): unknown;
}

interface PendingRequest<TPayload> {
  readonly id: string;
  readonly command: CommandType;
  readonly timeout: NodeJS.Timeout;
  readonly resolve: (value: TPayload) => void;
  readonly reject: (error: AppError) => void;
}

const defaultRequestTimeoutMs = 10_000;
const defaultMaxRestartAttempts = 3;
const defaultRestartBackoffMs = 500;

export class HelperSupervisor extends EventEmitter {
  private readonly helperPath: string;
  private readonly requestTimeoutMs: number;
  private readonly maxRestartAttempts: number;
  private readonly restartBackoffMs: number;
  private readonly spawnProcess: HelperProcessFactory;
  private readonly now: () => Date;
  private readonly createRequestId: () => string;
  private process: HelperChildProcess | undefined;
  private stdoutBuffer = '';
  private restartAttempt = 0;
  private stopping = false;
  private pendingRequests = new Map<string, PendingRequest<unknown>>();
  private state: HelperSupervisorState = { status: 'stopped', pid: undefined, restartAttempt: 0, connectedDeviceId: undefined, isScanning: false };

  constructor(options: HelperSupervisorOptions = {}) {
    super();
    this.helperPath = options.helperPath ?? resolveHelperPath();
    this.requestTimeoutMs = options.requestTimeoutMs ?? defaultRequestTimeoutMs;
    this.maxRestartAttempts = options.maxRestartAttempts ?? defaultMaxRestartAttempts;
    this.restartBackoffMs = options.restartBackoffMs ?? defaultRestartBackoffMs;
    this.spawnProcess = options.spawnProcess ?? defaultSpawnProcess;
    this.now = options.now ?? (() => new Date());
    this.createRequestId = options.createRequestId ?? (() => crypto.randomUUID());
  }

  get currentState(): HelperSupervisorState {
    return this.state;
  }

  start(): void {
    if (this.process !== undefined || this.state.status === 'restartExhausted') return;
    this.stopping = false;
    this.setState({ status: this.restartAttempt === 0 ? 'starting' : 'restarting' });
    const child = this.spawnProcess(this.helperPath);
    this.process = child;
    this.stdoutBuffer = '';
    this.setState({ pid: child.pid });

    child.stdout.on('data', (chunk: Buffer | string) => this.handleStdout(chunk));
    child.stderr.on('data', (chunk: Buffer | string) => this.emit('diagnostic', chunk.toString()));
    child.on('exit', (code, signal) => this.handleExit(code as number | null, signal as NodeJS.Signals | null));
    child.on('error', (error) => this.handleProcessError(error instanceof Error ? error : new Error(String(error))));

    this.writeMessage(clientHandshake(this.now()));
  }

  async stop(): Promise<void> {
    this.stopping = true;
    this.setState({ status: 'shuttingDown' });
    if (this.process !== undefined) {
      try {
        await this.request('helper.shutdown', { reason: 'Electron main process is shutting down.', gracePeriodMs: 500 }, { timeoutMs: 1_000 });
      } catch {
        // The helper may already be gone; kill below is the terminal cleanup path.
      }
      this.process.kill();
    }
      this.process = undefined;
    this.rejectAll(mapProtocolError('HELPER_SHUTTING_DOWN'));
    this.setState({ status: 'stopped', pid: undefined, isScanning: false, connectedDeviceId: undefined });
  }

  request<TCommand extends CommandType, TPayload = unknown>(
    command: TCommand,
    payload: CommandPayloadByType[TCommand],
    options: { timeoutMs?: number; signal?: AbortSignal } = {}
  ): Promise<TPayload> {
    const message: RequestMessage<TCommand> = {
      protocolVersion,
      kind: 'request',
      timestamp: this.now().toISOString(),
      id: this.createRequestId(),
      command,
      payload
    };
    const timeoutMs = options.timeoutMs ?? this.requestTimeoutMs;
    if (timeoutMs > 0) {
      message.metadata = { timeoutMs };
    }

    const validation = validateProtocolMessage(message);
    if (!validation.ok) return Promise.reject(mapProtocolError(validation.error));

    this.start();

    return new Promise<TPayload>((resolve, reject) => {
      const timeout = setTimeout(() => {
        this.pendingRequests.delete(message.id);
        reject(mapProtocolError('REQUEST_TIMEOUT'));
        this.sendCancellation(message.id, 'Request timed out.');
      }, timeoutMs);

      const pending: PendingRequest<TPayload> = {
        id: message.id,
        command,
        timeout,
        resolve,
        reject
      };
      this.pendingRequests.set(message.id, pending as PendingRequest<unknown>);

      const abort = (): void => {
        if (!this.pendingRequests.delete(message.id)) return;
        clearTimeout(timeout);
        reject(mapProtocolError('REQUEST_CANCELLED'));
        this.sendCancellation(message.id, 'Renderer request cancelled.');
      };
      if (options.signal?.aborted === true) {
        abort();
        return;
      }
      options.signal?.addEventListener('abort', abort, { once: true });

      this.writeMessage(message);
    });
  }

  cancel(requestId: string, reason = 'Renderer request cancelled.'): void {
    const pending = this.pendingRequests.get(requestId);
    if (pending !== undefined) {
      this.pendingRequests.delete(requestId);
      clearTimeout(pending.timeout);
      pending.reject(mapProtocolError('REQUEST_CANCELLED'));
    }
    this.sendCancellation(requestId, reason);
  }

  private handleStdout(chunk: Buffer | string): void {
    this.stdoutBuffer += chunk.toString();
    let newlineIndex = this.stdoutBuffer.indexOf('\n');
    while (newlineIndex >= 0) {
      const line = this.stdoutBuffer.slice(0, newlineIndex + 1);
      this.stdoutBuffer = this.stdoutBuffer.slice(newlineIndex + 1);
      this.handleLine(line);
      newlineIndex = this.stdoutBuffer.indexOf('\n');
    }
  }

  private handleLine(line: string): void {
    const parsed = parseProtocolLine(line);
    if (!parsed.ok) {
      this.emitHealth('degraded', parsed.error.message, parsed.error);
      return;
    }

    switch (parsed.value.kind) {
      case 'handshake':
        this.handleHandshake(parsed.value);
        break;
      case 'response':
        this.handleResponse(parsed.value);
        break;
      case 'event':
        this.handleEvent(parsed.value);
        break;
      case 'request':
        this.emitHealth('degraded', 'Helper sent an unexpected request to main.', mapProtocolError('PROTOCOL_MALFORMED_JSON'));
        break;
    }
  }

  private handleHandshake(message: HandshakeMessage): void {
    if (message.role !== 'helper' || message.selectedProtocolVersion !== protocolVersion) {
      this.emitHealth('restartExhausted', 'Helper protocol handshake failed.', mapProtocolError('PROTOCOL_VERSION_MISMATCH'));
      return;
    }
    this.restartAttempt = 0;
    this.setState({ status: 'ready', restartAttempt: 0 });
  }

  private handleResponse(message: ResponseMessage): void {
    const pending = this.pendingRequests.get(message.id);
    if (pending === undefined) return;
    if (pending.command !== message.command) {
      pending.reject(mapProtocolError('PROTOCOL_MALFORMED_JSON'));
      this.pendingRequests.delete(message.id);
      clearTimeout(pending.timeout);
      return;
    }

    this.pendingRequests.delete(message.id);
    clearTimeout(pending.timeout);
    if (message.ok) {
      pending.resolve(message.payload);
      return;
    }
    pending.reject(mapProtocolError(message.error ?? 'PROTOCOL_MALFORMED_JSON'));
  }

  private handleEvent<TEvent extends EventType>(message: EventMessage<TEvent>): void {
    this.updateBleState(message);
    const envelope: MightierEventEnvelope<TEvent> = { event: message.event, payload: message.payload };
    this.emit('event', envelope);
    if (message.event === 'helper.health') {
      this.emit(ipcChannels.helperEvent, envelope);
    }
  }

  private updateBleState<TEvent extends EventType>(message: EventMessage<TEvent>): void {
    if (message.event === 'connection.state') {
      const payload = message.payload as EventPayloadByType['connection.state'];
      this.setState({
        isScanning: payload.state === 'scanning',
      connectedDeviceId: payload.device?.id,
        status: this.state.status === 'restartExhausted' ? 'restartExhausted' : 'ready'
      });
    }
    if (message.event === 'helper.health') {
      const payload = message.payload as EventPayloadByType['helper.health'];
      this.setState({ status: payload.status, restartAttempt: payload.restartAttempt ?? this.restartAttempt });
    }
  }

  private handleExit(code: number | null, signal: NodeJS.Signals | null): void {
    const wasStopping = this.stopping;
    this.process = undefined;
    this.setState({ pid: undefined });
    if (wasStopping) return;

    const error = mapProtocolError({
      code: 'HELPER_CRASHED',
      message: `BLE helper exited unexpectedly${code === null ? '' : ` with code ${code}`}${signal === null ? '' : ` (${signal})`}.`,
      retryable: true
    });
    this.rejectAll(error);
    this.emitHealth('crashed', error.message, error);

    if (this.restartAttempt >= this.maxRestartAttempts) {
      const exhausted = mapProtocolError('HELPER_RESTART_EXHAUSTED');
      this.setState({ status: 'restartExhausted' });
      this.emitHealth('restartExhausted', exhausted.message, exhausted);
      return;
    }

    this.restartAttempt += 1;
    this.setState({ status: 'restarting', restartAttempt: this.restartAttempt });
    this.emitHealth('restarting', 'Connection interrupted, retrying...', undefined, this.restartAttempt);
    setTimeout(() => this.start(), this.restartBackoffMs * this.restartAttempt);
  }

  private handleProcessError(error: Error): void {
    this.emitHealth('degraded', error.message, mapProtocolError('HELPER_CRASHED'));
  }

  private writeMessage(message: ProtocolMessage): void {
    if (this.process === undefined) throw mapProtocolError('HELPER_CRASHED');
    const validation = validateProtocolMessage(message);
    if (!validation.ok) throw mapProtocolError(validation.error);
    this.process.stdin.write(`${JSON.stringify(message)}\n`);
  }

  private sendCancellation(targetRequestId: string, reason: string): void {
    if (this.process === undefined) return;
    const cancelMessage: RequestMessage<'request.cancel'> = {
      protocolVersion,
      kind: 'request',
      timestamp: this.now().toISOString(),
      id: this.createRequestId(),
      command: 'request.cancel',
      payload: { targetRequestId, reason }
    };
    this.writeMessage(cancelMessage);
  }

  private rejectAll(error: AppError): void {
    for (const pending of this.pendingRequests.values()) {
      clearTimeout(pending.timeout);
      pending.reject(error);
    }
    this.pendingRequests.clear();
  }

  private emitHealth(status: EventPayloadByType['helper.health']['status'], message: string, error?: ProtocolErrorEnvelope | AppError, restartAttempt?: number): void {
    const payload: EventPayloadByType['helper.health'] = {
      status,
      message,
      ...(this.state.pid === undefined ? {} : { pid: this.state.pid }),
      ...(restartAttempt === undefined ? {} : { restartAttempt }),
      ...(error === undefined ? {} : { error: toProtocolError(error) })
    };
    this.emit('event', { event: 'helper.health', payload } satisfies MightierEventEnvelope<'helper.health'>);
  }

  private setState(patch: Partial<HelperSupervisorState>): void {
    this.state = { ...this.state, ...patch };
  }
}

export function mapProtocolError(error: ProtocolErrorEnvelope | ErrorCode): AppError {
  const envelope = typeof error === 'string' ? { code: error, message: userSafeErrorMessages[error], retryable: isRetryable(error) } : error;
  const details = envelope.details === undefined ? undefined : envelope.details;
  return {
    code: envelope.code,
    message: userSafeErrorMessages[envelope.code] ?? envelope.message,
    retryable: envelope.retryable,
    ...(details === undefined ? {} : { details })
  };
}

export function resolveHelperPath(): string {
  if (app.isPackaged) {
    return path.join(process.resourcesPath, 'MightierBLEHelper');
  }
  return path.resolve(__dirname, '../../native/MightierBLEHelper/.build/debug/MightierBLEHelper');
}

function defaultSpawnProcess(helperPath: string): HelperChildProcess {
  return spawn(helperPath, [], { stdio: ['pipe', 'pipe', 'pipe'] }) as unknown as HelperChildProcess;
}

function clientHandshake(now: Date): HandshakeMessage {
  return {
    protocolVersion,
    kind: 'handshake',
    timestamp: now.toISOString(),
    role: 'client',
    id: crypto.randomUUID(),
    supportedProtocolVersions: [protocolVersion],
    capabilities: helperCapabilities
  };
}

function isRetryable(code: ErrorCode): boolean {
  return code === 'HELPER_CRASHED' || code === 'REQUEST_TIMEOUT' || code === 'BLE_CONNECTION_FAILED' || code === 'MIDI_QUEUE_FULL';
}

function toProtocolError(error: ProtocolErrorEnvelope | AppError): ProtocolErrorEnvelope {
  return {
    code: error.code,
    message: error.message,
    retryable: error.retryable,
    ...(error.details === undefined ? {} : { details: error.details })
  };
}
