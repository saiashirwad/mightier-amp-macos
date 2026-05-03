import { test, expect } from '@playwright/test';

test.describe('Connection and Editor UI', () => {
  test.skip('discovers devices, connects, and commits parameters on slider drag', async ({ page }) => {
    await page.goto('http://localhost:3000'); 
    
    await page.evaluate(() => {
      (window as any).mightier = {
        scan: { start: () => Promise.resolve(), stop: () => Promise.resolve() },
        connect: () => Promise.resolve(),
        disconnect: () => Promise.resolve(),
        parameters: { commit: () => Promise.resolve() },
        channel: { select: () => Promise.resolve() },
        on: (event: string, cb: any) => {
          if (!(window as any)._mightierListeners) (window as any)._mightierListeners = {};
          if (!(window as any)._mightierListeners[event]) (window as any)._mightierListeners[event] = [];
          (window as any)._mightierListeners[event].push(cb);
          return () => {};
        }
      };
      
      (window as any)._commitSpy = [];
      const originalCommit = (window as any).mightier.parameters.commit;
      (window as any).mightier.parameters.commit = (slot: number, param: string, value: number) => {
        (window as any)._commitSpy.push({ slot, param, value });
        return originalCommit(slot, param, value);
      };
    });

    await page.evaluate(() => {
      if ((window as any)._mightierListeners['scan.result']) {
        (window as any)._mightierListeners['scan.result'].forEach((cb: any) => 
          cb({ id: 'e2e-device', name: 'NUX MIGHTY E2E', rssi: -40, serviceUUIDs: [] })
        );
      }
    });

    await expect(page.locator('[data-testid="device-list"]')).toBeVisible();
    await expect(page.locator('[data-testid="connect-device-NUX MIGHTY E2E"]')).toBeVisible();

    await page.locator('[data-testid="connect-device-NUX MIGHTY E2E"]').click();

    await page.evaluate(() => {
      if ((window as any)._mightierListeners['connection.state']) {
        (window as any)._mightierListeners['connection.state'].forEach((cb: any) => 
          cb({ state: 'connected', message: 'Connected' })
        );
      }
    });

    await expect(page.locator('[data-testid="effects-chain"]')).toBeVisible();

    await page.locator('[data-testid="slot-2"]').click();

    const slider = page.locator('[data-testid="parameter-gain-slider"]');
    await expect(slider).toBeVisible();

    await slider.focus();
    await slider.evaluate((node: HTMLInputElement) => {
      node.value = '80';
      node.dispatchEvent(new Event('input', { bubbles: true }));
      node.dispatchEvent(new Event('change', { bubbles: true }));
      node.dispatchEvent(new MouseEvent('mouseup', { bubbles: true }));
    });

    const commits = await page.evaluate(() => (window as any)._commitSpy);
    expect(commits.length).toBe(1);
    expect(commits[0]).toEqual({ slot: 2, param: 'gain', value: 80 });
  });
});
