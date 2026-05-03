import { contextBridge, ipcRenderer } from 'electron';
import { ipcChannels, type MightierApi, type MightierEventCallback, type MightierEventEnvelope, type MightierEventName, type ScanStartOptions } from '../shared/api';
import type { AppInfo } from '../shared/types';
import type { ChannelID, PresetDocument } from '../shared/protocol/types';
import type { Preset } from '../shared/domain/preset';
import type { PresetImportPreview, PresetImportResult, StoredPreset } from '../shared/storage/types';

const subscriptions = new Map<MightierEventCallback, (event: Electron.IpcRendererEvent, envelope: MightierEventEnvelope) => void>();

function invokeHelper(command: string, payload: Record<string, unknown>, timeoutMs?: number): Promise<unknown> {
  return ipcRenderer.invoke(ipcChannels.helperRequest, { command, payload, ...(timeoutMs === undefined ? {} : { timeoutMs }) });
}

function assertEventName(event: string): asserts event is MightierEventName {
  if (!['scan.result', 'connection.state', 'midi.inbound', 'device.profile', 'helper.health'].includes(event)) {
    throw new Error('Unknown Mightier event subscription.');
  }
}

const api: MightierApi = Object.freeze({
  getAppInfo: async (): Promise<AppInfo> => ipcRenderer.invoke(ipcChannels.appInfo) as Promise<AppInfo>,
  scan: Object.freeze({
    start: async (options: ScanStartOptions = {}): Promise<void> => {
      await invokeHelper('scan.start', options as Record<string, unknown>, options.scanTimeoutMs);
    },
    stop: async (): Promise<void> => {
      await invokeHelper('scan.stop', {});
    }
  }),
  connect: async (deviceId: string): Promise<void> => {
    await invokeHelper('connect', { deviceId });
  },
  disconnect: async (): Promise<void> => {
    await invokeHelper('disconnect', {});
  },
  parameters: Object.freeze({
    commit: async (slotId: number, parameterId: string, value: number): Promise<void> => {
      await invokeHelper('parameter.commit', { slot: slotId, parameter: parameterId, value });
    }
  }),
  channel: Object.freeze({
    select: async (channel: ChannelID): Promise<void> => {
      await invokeHelper('channel.select', { channel });
    }
  }),
  presets: Object.freeze({
    read: async (channel?: ChannelID): Promise<unknown> => invokeHelper('preset.read', channel === undefined ? {} : { channel }),
    write: async (preset: PresetDocument, targetChannel?: ChannelID): Promise<void> => {
      await invokeHelper('preset.write', { preset, ...(targetChannel === undefined ? {} : { targetChannel }) });
    }
  }),
  qr: Object.freeze({
    encode: async (preset: Preset): Promise<string> => ipcRenderer.invoke(ipcChannels.qrEncode, preset) as Promise<string>,
    decode: async (payload: string): Promise<Preset> => ipcRenderer.invoke(ipcChannels.qrDecode, payload) as Promise<Preset>,
    importImage: async (): Promise<Preset> => ipcRenderer.invoke(ipcChannels.qrImportImage) as Promise<Preset>
  }),
  storage: Object.freeze({
    list: async (): Promise<StoredPreset[]> => ipcRenderer.invoke(ipcChannels.storageList) as Promise<StoredPreset[]>,
    save: async (preset: Preset, id?: string): Promise<StoredPreset> => ipcRenderer.invoke(ipcChannels.storageSave, preset, id) as Promise<StoredPreset>,
    delete: async (id: string): Promise<void> => {
      await ipcRenderer.invoke(ipcChannels.storageDelete, id);
    },
    search: async (query: string): Promise<StoredPreset[]> => ipcRenderer.invoke(ipcChannels.storageSearch, query) as Promise<StoredPreset[]>,
    previewImport: async (): Promise<PresetImportPreview> => ipcRenderer.invoke(ipcChannels.storagePreviewImport) as Promise<PresetImportPreview>,
    importPreview: async (preview: PresetImportPreview): Promise<PresetImportResult> => ipcRenderer.invoke(ipcChannels.storageImportPreview, preview) as Promise<PresetImportResult>,
    exportPresets: async (ids: string[]): Promise<string | undefined> => ipcRenderer.invoke(ipcChannels.storageExportPresets, ids) as Promise<string | undefined>
  }),
  on: <TEvent extends MightierEventName>(event: TEvent, callback: MightierEventCallback<TEvent>): (() => void) => {
    assertEventName(event);
    const listener = (_ipcEvent: Electron.IpcRendererEvent, envelope: MightierEventEnvelope): void => {
      if (envelope.event === event) callback(envelope.payload as never);
    };
    subscriptions.set(callback as MightierEventCallback, listener);
    ipcRenderer.on(ipcChannels.helperEvent, listener);
    return () => api.off(event, callback);
  },
  off: <TEvent extends MightierEventName>(_event: TEvent, callback: MightierEventCallback<TEvent>): void => {
    const listener = subscriptions.get(callback as MightierEventCallback);
    if (listener !== undefined) {
      ipcRenderer.removeListener(ipcChannels.helperEvent, listener);
      subscriptions.delete(callback as MightierEventCallback);
    }
  }
});

contextBridge.exposeInMainWorld('mightier', api);
