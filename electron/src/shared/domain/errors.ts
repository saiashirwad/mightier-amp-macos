export type ValidationErrorCode =
  | 'invalidEffectSlot'
  | 'invalidEffectSelection'
  | 'invalidParameterValue'
  | 'invalidFirmwareVersion'
  | 'unsupportedQRPrefix'
  | 'unsupportedQRDeviceID'
  | 'unsupportedStorageVersion'
  | 'emptyCategories';

export class ValidationError extends Error {
  readonly code: ValidationErrorCode;
  readonly details: Readonly<Record<string, unknown>>;

  constructor(code: ValidationErrorCode, message: string, details: Readonly<Record<string, unknown>> = {}) {
    super(message);
    this.name = 'ValidationError';
    this.code = code;
    this.details = details;
  }
}
