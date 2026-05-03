import { readFileSync } from 'node:fs';
import path from 'node:path';
import { describe, expect, it } from 'vitest';

const sharedTypes = readFileSync(path.resolve(__dirname, '../../../src/shared/types.ts'), 'utf8');
const apiSource = readFileSync(path.resolve(__dirname, '../../../src/shared/api.ts'), 'utf8');
const ipcHandlersSource = readFileSync(path.resolve(__dirname, '../../../src/main/ipcHandlers.ts'), 'utf8');
const preloadSource = readFileSync(path.resolve(__dirname, '../../../src/preload/index.ts'), 'utf8');

describe('IPC protocol contract', () => {
  it('uses a typed app info channel from preload to main', () => {
    expect(sharedTypes).toContain('interface MightierApi');
    expect(apiSource).toContain('helperRequest');
    expect(sharedTypes).toContain('getAppInfo');
    expect(ipcHandlersSource).toContain('ipcMain.handle(ipcChannels.appInfo');
    expect(preloadSource).toContain('ipcRenderer.invoke(ipcChannels.appInfo)');
  });
});
