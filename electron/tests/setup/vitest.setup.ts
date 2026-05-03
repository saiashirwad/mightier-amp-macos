import '@testing-library/jest-dom/vitest';

beforeEach(() => {
  Object.defineProperty(window, 'mightier', {
    configurable: true,
    value: Object.freeze({
      getAppInfo: async () => ({ name: 'Mightier Amp', version: '0.1.0', environment: 'test' })
    })
  });
});
