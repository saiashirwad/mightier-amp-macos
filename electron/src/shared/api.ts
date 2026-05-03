import type {
  ChannelID,
  CommandPayloadByType,
  CommandType,
  ErrorCode,
  EventPayloadByType,
  EventType,
  PresetDocument
} from './protocol/types';
import type { Preset } from './domain/preset';
import type { PresetImportPreview, PresetImportResult, StoredPreset } from './storage/types';

export interface AppError {
  readonly code: ErrorCode;
  readonly message: string;
  readonly retryable: boolean;
  readonly details?: Record<string, unknown>;
}

export interface ScanStartOptions {
  readonly allowDuplicates?: boolean;
  readonly scanTimeoutMs?: number;
}

export type MightierEventName = EventType;

export type MightierEventPayloads = EventPayloadByType;

export interface MightierEventEnvelope<TEvent extends MightierEventName = MightierEventName> {
  readonly event: TEvent;
  readonly payload: MightierEventPayloads[TEvent];
}

export type MightierEventCallback<TEvent extends MightierEventName = MightierEventName> = (payload: MightierEventPayloads[TEvent]) => void;

export interface MightierApi {
  readonly getAppInfo: () => Promise<import('./types').AppInfo>;
  readonly scan: {
    readonly start: (options?: ScanStartOptions) => Promise<void>;
    readonly stop: () => Promise<void>;
  };
  readonly connect: (deviceId: string) => Promise<void>;
  readonly disconnect: () => Promise<void>;
  readonly parameters: {
    readonly commit: (slotId: number, parameterId: string, value: number) => Promise<void>;
  };
  readonly channel: {
    readonly select: (channel: ChannelID) => Promise<void>;
  };
  readonly presets: {
    readonly read: (channel?: ChannelID) => Promise<unknown>;
    readonly write: (preset: PresetDocument, targetChannel?: ChannelID) => Promise<void>;
  };
  readonly qr: {
    readonly encode: (preset: Preset) => Promise<string>;
    readonly decode: (payload: string) => Promise<Preset>;
    readonly importImage: () => Promise<Preset>;
  };
  readonly storage: {
    readonly list: () => Promise<StoredPreset[]>;
    readonly save: (preset: Preset, id?: string) => Promise<StoredPreset>;
    readonly delete: (id: string) => Promise<void>;
    readonly search: (query: string) => Promise<StoredPreset[]>;
    readonly previewImport: () => Promise<PresetImportPreview>;
    readonly importPreview: (preview: PresetImportPreview) => Promise<PresetImportResult>;
    readonly exportPresets: (ids: string[]) => Promise<string | undefined>;
  };
  readonly on: <TEvent extends MightierEventName>(event: TEvent, callback: MightierEventCallback<TEvent>) => () => void;
  readonly off: <TEvent extends MightierEventName>(event: TEvent, callback: MightierEventCallback<TEvent>) => void;
}

export interface RendererCommand<TCommand extends CommandType = CommandType> {
  readonly command: TCommand;
  readonly payload: CommandPayloadByType[TCommand];
  readonly timeoutMs?: number;
}

export const ipcChannels = {
  appInfo: 'app:get-info',
  helperRequest: 'helper:request',
  helperCancel: 'helper:cancel',
  helperEvent: 'helper:event',
  qrEncode: 'qr:encode',
  qrDecode: 'qr:decode',
  qrImportImage: 'qr:import-image',
  storageList: 'storage:list',
  storageSave: 'storage:save',
  storageDelete: 'storage:delete',
  storageSearch: 'storage:search',
  storagePreviewImport: 'storage:preview-import',
  storageImportPreview: 'storage:import-preview',
  storageExportPresets: 'storage:export-presets'
} as const;

export const userSafeErrorMessages: Record<ErrorCode, string> = {
  PROTOCOL_VERSION_MISMATCH: 'The BLE helper protocol is incompatible',
  PROTOCOL_MALFORMED_JSON: 'The BLE helper sent an invalid message',
  BLE_POWERED_OFF: 'Bluetooth is turned off',
  BLE_UNAUTHORIZED: 'Bluetooth permission required',
  BLE_DEVICE_NOT_FOUND: 'Device not found',
  BLE_CONNECTION_FAILED: 'Unable to connect to device',
  BLE_WRITE_FAILED: 'Unable to write to device',
  MIDI_QUEUE_FULL: 'The MIDI command queue is full',
  HELPER_CRASHED: 'Connection interrupted, retrying...',
  HELPER_RESTART_EXHAUSTED: 'Unable to connect to helper',
  REQUEST_CANCELLED: 'Request cancelled',
  REQUEST_TIMEOUT: 'Request timed out',
  HELPER_SHUTTING_DOWN: 'Helper is shutting down'
};
