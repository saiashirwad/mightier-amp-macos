import { readFileSync } from 'node:fs';
import path from 'node:path';
import { describe, expect, it } from 'vitest';

const mainSource = readFileSync(path.resolve(__dirname, '../../../src/main/index.ts'), 'utf8');

describe('main process security defaults', () => {
  it('keeps renderer Node APIs disabled and isolation enabled', () => {
    expect(mainSource).toContain('nodeIntegration: false');
    expect(mainSource).toContain('contextIsolation: true');
    expect(mainSource).toContain('sandbox: true');
    expect(mainSource).not.toContain('nodeIntegration: true');
    expect(mainSource).not.toContain('contextIsolation: false');
  });

  it('blocks arbitrary navigation and new windows', () => {
    expect(mainSource).toContain("webContents.on('will-navigate'");
    expect(mainSource).toContain('event.preventDefault()');
    expect(mainSource).toContain('setWindowOpenHandler');
    expect(mainSource).toContain("action: 'deny'");
  });

  it('sets a restrictive content security policy', () => {
    expect(mainSource).toContain("default-src 'self'");
    expect(mainSource).toContain("object-src 'none'");
    expect(mainSource).toContain("frame-ancestors 'none'");
    expect(mainSource).toContain('Content-Security-Policy');
  });
});
