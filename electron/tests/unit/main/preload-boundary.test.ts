import { readFileSync } from 'node:fs';
import path from 'node:path';
import { describe, expect, it } from 'vitest';

const preloadSource = readFileSync(path.resolve(__dirname, '../../../src/preload/index.ts'), 'utf8');

describe('preload API boundary', () => {
  it('exposes only typed APIs through contextBridge', () => {
    expect(preloadSource).toContain('contextBridge.exposeInMainWorld');
    expect(preloadSource).toContain('getAppInfo');
    expect(preloadSource).not.toContain("exposeInMainWorld('ipcRenderer'");
    expect(preloadSource).not.toContain('exposeInMainWorld("ipcRenderer"');
  });
});
