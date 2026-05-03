import { app, BrowserWindow, shell, session } from 'electron';
import started from 'electron-squirrel-startup';
import path from 'node:path';
import type { AppInfo, AppEnvironment } from '../shared/types';
import { HelperSupervisor } from './helperSupervisor';
import { registerIpcHandlers as registerHelperIpcHandlers } from './ipcHandlers';

declare const MAIN_WINDOW_WEBPACK_ENTRY: string;
declare const MAIN_WINDOW_PRELOAD_WEBPACK_ENTRY: string;

export const rendererCsp = [
  "default-src 'self'",
  "script-src 'self'",
  "style-src 'self' 'unsafe-inline'",
  "img-src 'self' data:",
  "font-src 'self'",
  "connect-src 'self'",
  "object-src 'none'",
  "base-uri 'none'",
  "form-action 'none'",
  "frame-ancestors 'none'"
].join('; ');

const allowedNavigationOrigins = new Set(['file://']);

export function createAppInfo(environment: AppEnvironment = app.isPackaged ? 'production' : 'development'): AppInfo {
  return {
    name: 'Mightier Amp',
    version: app.getVersion(),
    environment
  };
}

export function isAllowedNavigation(targetUrl: string): boolean {
  try {
    const parsedUrl = new URL(targetUrl);
    return allowedNavigationOrigins.has(parsedUrl.protocol);
  } catch {
    return false;
  }
}

export function registerSecurityHeaders(): void {
  session.defaultSession.setPermissionRequestHandler((webContents, permission, callback) => {
    const isCamera = permission === 'media';
    const isRenderer = webContents.getURL().startsWith('file://') || webContents.getURL().startsWith('http://localhost');
    callback(isCamera && isRenderer);
  });

  session.defaultSession.webRequest.onHeadersReceived((details, callback) => {
    callback({
      responseHeaders: {
        ...details.responseHeaders,
        'Content-Security-Policy': [rendererCsp],
        'X-Content-Type-Options': ['nosniff'],
        'Referrer-Policy': ['no-referrer']
      }
    });
  });
}

export function registerIpcHandlers(supervisor = new HelperSupervisor()): HelperSupervisor {
  registerHelperIpcHandlers({ supervisor, createAppInfo });
  return supervisor;
}

export function createMainWindow(): BrowserWindow {
  const mainWindow = new BrowserWindow({
    width: 1180,
    height: 760,
    minWidth: 960,
    minHeight: 640,
    title: 'Mightier Amp',
    webPreferences: {
      preload: MAIN_WINDOW_PRELOAD_WEBPACK_ENTRY,
      nodeIntegration: false,
      contextIsolation: true,
      sandbox: true,
      webSecurity: true,
      allowRunningInsecureContent: false,
      spellcheck: false
    }
  });

  mainWindow.webContents.on('will-navigate', (event, targetUrl) => {
    if (!isAllowedNavigation(targetUrl)) {
      event.preventDefault();
    }
  });

  mainWindow.webContents.setWindowOpenHandler(({ url }) => {
    if (url.startsWith('https://')) {
      void shell.openExternal(url);
    }

    return { action: 'deny' };
  });

  void mainWindow.loadURL(MAIN_WINDOW_WEBPACK_ENTRY);

  return mainWindow;
}

if (started) {
  app.quit();
}

app.whenReady().then(() => {
  registerSecurityHeaders();
  const helperSupervisor = registerIpcHandlers();
  createMainWindow();

  app.on('before-quit', () => {
    void helperSupervisor.stop();
  });

  app.on('activate', () => {
    if (BrowserWindow.getAllWindows().length === 0) {
      createMainWindow();
    }
  });
});

app.on('window-all-closed', () => {
  if (process.platform !== 'darwin') {
    app.quit();
  }
});

export const appRoot = path.resolve(__dirname, '..');
