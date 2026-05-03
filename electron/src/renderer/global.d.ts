import type { MightierApi } from '../shared/types';

declare global {
  interface Window {
    readonly mightier: MightierApi;
  }
}

export {};
