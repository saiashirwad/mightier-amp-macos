export type AppEnvironment = 'development' | 'test' | 'production';

export interface AppInfo {
  readonly name: 'Mightier Amp';
  readonly version: string;
  readonly environment: AppEnvironment;
}

export type { AppError, MightierEventCallback, MightierEventEnvelope, MightierEventName } from './api';
import type { MightierApi as CapabilityMightierApi } from './api';

export interface MightierApi extends CapabilityMightierApi {
  readonly getAppInfo: CapabilityMightierApi['getAppInfo'];
}

declare global {
  interface Window {
    readonly mightier: MightierApi;
  }
}

export {};
