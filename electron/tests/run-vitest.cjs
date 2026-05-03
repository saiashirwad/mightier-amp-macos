const { spawnSync } = require('node:child_process');
const path = require('node:path');

const vitestBin = path.join(__dirname, '..', 'node_modules', '.bin', 'vitest');
const runnerOnlyFlags = new Set(['--runInBand', '--fixtures-only', '--core', '--storage', '--qr']);
const forwardedArgs = process.argv.slice(2).filter((arg) => !runnerOnlyFlags.has(arg));
const result = spawnSync(vitestBin, ['--run', ...forwardedArgs], { stdio: 'inherit' });

process.exit(result.status ?? 1);
