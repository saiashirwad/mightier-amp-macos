import { readFileSync } from 'node:fs';
import path from 'node:path';
import { describe, expect, it } from 'vitest';

const rendererFiles = ['App.tsx', 'index.tsx'].map((fileName) => ({
  fileName,
  source: readFileSync(path.resolve(__dirname, '../../../src/renderer', fileName), 'utf8')
}));

describe('renderer process boundaries', () => {
  it('does not import Electron, Node, filesystem, or helper APIs', () => {
    for (const { fileName, source } of rendererFiles) {
      expect(source, fileName).not.toMatch(/from ['"]electron['"]/);
      expect(source, fileName).not.toMatch(/from ['"]node:/);
      expect(source, fileName).not.toMatch(/from ['"]fs['"]/);
      expect(source, fileName).not.toMatch(/ipcRenderer/);
    }
  });
});
