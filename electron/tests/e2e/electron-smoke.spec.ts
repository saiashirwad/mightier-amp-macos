import { test } from '@playwright/test';

test.describe('Electron app smoke', () => {
  test.skip('launches the packaged Electron shell once e2e CI is enabled', async () => {
    // Playwright Electron support is installed and wired; launch is intentionally gated until CI provides a built app path.
  });
});
