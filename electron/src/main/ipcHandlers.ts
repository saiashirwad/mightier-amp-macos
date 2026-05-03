import { BrowserWindow, dialog, ipcMain, type IpcMainInvokeEvent } from 'electron';
import { ipcChannels, type RendererCommand } from '../shared/api';
import { commandTypes } from '../shared/protocol/schema';
import { validateProtocolMessage } from '../shared/protocol/validation';
import type { AppInfo, AppEnvironment } from '../shared/types';
import type { CommandType, RequestMessage } from '../shared/protocol/types';
import { mapProtocolError, type HelperSupervisor } from './helperSupervisor';
import { QRGenerator } from '../shared/qr/QRGenerator';
import { QRDecoder } from '../shared/qr/QRDecoder';
import { QRImageImporter } from '../shared/qr/QRImageImporter';
import type { Preset } from '../shared/domain/preset';
import { validatePreset } from '../shared/domain/preset';
import { assertPresetStorageID, PresetStorageService } from './storage/PresetStorageService';
import { PresetImportService } from './storage/PresetImportService';
import { PresetExportService } from './storage/PresetExportService';
import type { PresetImportPreview } from '../shared/storage/types';

export interface RegisterIpcHandlersOptions {
  readonly supervisor: HelperSupervisor;
  readonly createAppInfo: (environment?: AppEnvironment) => AppInfo;
  readonly storageService?: PresetStorageService;
  readonly importService?: PresetImportService;
  readonly exportService?: PresetExportService;
}

const commandSet = new Set<string>(commandTypes);

export function registerIpcHandlers({ supervisor, createAppInfo, storageService = new PresetStorageService(), importService = new PresetImportService(), exportService = new PresetExportService() }: RegisterIpcHandlersOptions): void {
  const qrGenerator = new QRGenerator();
  const qrDecoder = new QRDecoder();
  const qrImageImporter = new QRImageImporter({ decoder: qrDecoder });
  ipcMain.handle(ipcChannels.appInfo, () => createAppInfo());
  ipcMain.handle(ipcChannels.helperRequest, (_event: IpcMainInvokeEvent, command: unknown) => {
    const parsed = validateRendererCommand(command);
    return supervisor.request(parsed.command, parsed.payload, parsed.timeoutMs === undefined ? {} : { timeoutMs: parsed.timeoutMs });
  });
  ipcMain.handle(ipcChannels.helperCancel, (_event: IpcMainInvokeEvent, requestId: unknown, reason: unknown) => {
    if (typeof requestId !== 'string' || requestId.length === 0) throw mapProtocolError('PROTOCOL_MALFORMED_JSON');
    supervisor.cancel(requestId, typeof reason === 'string' ? reason : undefined);
  });
  ipcMain.handle(ipcChannels.qrEncode, (_event: IpcMainInvokeEvent, preset: unknown) => qrGenerator.generateBinary(assertPreset(preset)).qr);
  ipcMain.handle(ipcChannels.qrDecode, (_event: IpcMainInvokeEvent, payload: unknown) => {
    if (typeof payload !== 'string' || payload.length === 0) throw mapProtocolError('PROTOCOL_MALFORMED_JSON');
    return qrDecoder.decode(payload).preset;
  });
  ipcMain.handle(ipcChannels.qrImportImage, async () => {
    const result = await dialog.showOpenDialog({ filters: [{ name: 'Images', extensions: ['png', 'jpg', 'jpeg'] }], properties: ['openFile'] });
    if (result.canceled || result.filePaths[0] === undefined) throw mapProtocolError('REQUEST_CANCELLED');
    return (await qrImageImporter.importPresetFromFile(result.filePaths[0])).preset;
  });
  ipcMain.handle(ipcChannels.storageList, async () => (await storageService.loadPresets()).presets);
  ipcMain.handle(ipcChannels.storageSave, (_event: IpcMainInvokeEvent, preset: unknown, id: unknown) => storageService.savePreset(assertPreset(preset), typeof id === 'string' ? assertPresetStorageID(id) : undefined));
  ipcMain.handle(ipcChannels.storageDelete, async (_event: IpcMainInvokeEvent, id: unknown) => {
    if (typeof id !== 'string' || id.length === 0) throw mapProtocolError('PROTOCOL_MALFORMED_JSON');
    await storageService.deletePreset(assertPresetStorageID(id));
  });
  ipcMain.handle(ipcChannels.storageSearch, (_event: IpcMainInvokeEvent, query: unknown) => storageService.searchPresets(typeof query === 'string' ? query : ''));
  ipcMain.handle(ipcChannels.storagePreviewImport, () => importService.previewImportFromDialog());
  ipcMain.handle(ipcChannels.storageImportPreview, (_event: IpcMainInvokeEvent, preview: unknown) => importService.insert(importService.validatePreview(assertImportPreview(preview)), storageService));
  ipcMain.handle(ipcChannels.storageExportPresets, async (_event: IpcMainInvokeEvent, ids: unknown) => {
    if (!Array.isArray(ids) || !ids.every((id) => typeof id === 'string')) throw mapProtocolError('PROTOCOL_MALFORMED_JSON');
    const presets = (await storageService.loadPresets()).presets.filter((stored) => ids.includes(stored.id)).map((stored) => stored.preset);
    return exportService.savePresetWrappersWithDialog(presets);
  });

  supervisor.on('event', (envelope) => {
    for (const window of BrowserWindow.getAllWindows()) {
      window.webContents.send(ipcChannels.helperEvent, envelope);
    }
  });
}

export function validateRendererCommand(value: unknown): RendererCommand {
  if (!isRecord(value) || typeof value.command !== 'string' || !commandSet.has(value.command)) {
    throw mapProtocolError('PROTOCOL_MALFORMED_JSON');
  }
  if (!isRecord(value.payload)) throw mapProtocolError('PROTOCOL_MALFORMED_JSON');
  const command = value.command as CommandType;
  const request: RequestMessage = {
    protocolVersion: '1.0.0',
    kind: 'request',
    timestamp: new Date().toISOString(),
    id: 'renderer-validation',
    command,
    payload: value.payload as never
  };
  const validation = validateProtocolMessage(request);
  if (!validation.ok) throw mapProtocolError(validation.error);
  if (value.timeoutMs !== undefined && (typeof value.timeoutMs !== 'number' || !Number.isInteger(value.timeoutMs) || value.timeoutMs <= 0)) {
    throw mapProtocolError('PROTOCOL_MALFORMED_JSON');
  }
  return {
    command,
    payload: value.payload as never,
    ...(value.timeoutMs === undefined ? {} : { timeoutMs: value.timeoutMs as number })
  };
}

function assertPreset(value: unknown): Preset {
  try {
    validatePreset(value as Preset);
    return value as Preset;
  } catch {
    throw mapProtocolError('PROTOCOL_MALFORMED_JSON');
  }
}

function assertImportPreview(value: unknown): PresetImportPreview {
  if (!isRecord(value) || !Array.isArray(value.presets)) throw mapProtocolError('PROTOCOL_MALFORMED_JSON');
  return value as unknown as PresetImportPreview;
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value);
}
