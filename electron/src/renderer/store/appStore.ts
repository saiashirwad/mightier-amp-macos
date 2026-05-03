import { useSyncExternalStore } from 'react';

type AppState = {
  isSidebarOpen: boolean;
};

let state: AppState = {
  isSidebarOpen: true,
};

const listeners = new Set<() => void>();

export const appStore = {
  getState: () => state,
  setState: (newState: Partial<AppState>) => {
    state = { ...state, ...newState };
    listeners.forEach((listener) => listener());
  },
  subscribe: (listener: () => void) => {
    listeners.add(listener);
    return () => listeners.delete(listener);
  },
};

export function useAppStore(): AppState {
  return useSyncExternalStore(appStore.subscribe, appStore.getState);
}
