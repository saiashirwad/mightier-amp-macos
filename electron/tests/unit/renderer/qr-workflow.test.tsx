import * as React from 'react';
import { describe, it, expect, beforeEach, vi } from 'vitest';
import { render, screen, fireEvent, waitFor } from '@testing-library/react';
import '@testing-library/jest-dom';
import { App } from '../../../src/renderer/App';
import * as useBLEStateModule from '../../../src/renderer/hooks/useBLEState';
import * as useEffectsChainModule from '../../../src/renderer/hooks/useEffectsChain';

// Mock dependencies
vi.mock('../../../src/renderer/hooks/useBLEState');
vi.mock('../../../src/renderer/hooks/useEffectsChain');
vi.mock('qrcode', () => ({
  default: {
    toDataURL: vi.fn().mockResolvedValue('data:image/png;base64,mockQrData')
  }
}));
vi.mock('jsqr', () => ({ default: vi.fn() }));

// Mock window.mightier
const mockMightier = {
  qr: {
    encode: vi.fn(),
    decode: vi.fn(),
    importImage: vi.fn()
  },
  presets: {
    read: vi.fn()
  },
  storage: {
    list: vi.fn().mockResolvedValue([]),
    search: vi.fn().mockResolvedValue([]),
    save: vi.fn(),
    delete: vi.fn()
  }
};

describe('QR Workflow in Renderer', () => {
  beforeEach(() => {
    Object.defineProperty(window, 'mightier', { value: mockMightier, configurable: true, writable: true });
    window.HTMLMediaElement.prototype.play = vi.fn().mockResolvedValue(undefined);
    vi.clearAllMocks();
    
    // Default mocks
    vi.mocked(useBLEStateModule.useBLEState).mockReturnValue({
      connectionState: 'connected',
      devices: []
    });
    
    vi.mocked(useEffectsChainModule.useEffectsChain).mockReturnValue({
      slots: [],
      selectedSlotId: -1,
      currentSlot: undefined,
      currentEffect: undefined,
      availableEffects: [],
      slotEffects: {},
      slotEnabled: {},
      selectSlot: vi.fn(),
      selectEffect: vi.fn(),
      toggleSlot: vi.fn()
    });

    mockMightier.presets.read.mockResolvedValue({ name: 'My Preset' });
    mockMightier.qr.encode.mockResolvedValue('nux://MightyAmp:test');
  });

  it('renders scan and share buttons when connected', async () => {
    render(<App />);
    expect(screen.getByTestId('scan-qr-button')).toBeInTheDocument();
    expect(screen.getByTestId('share-qr-button')).toBeInTheDocument();
    await screen.findByText('Local Presets');
  });

  it('opens share sheet and generates QR code', async () => {
    render(<App />);
    await screen.findByText('Local Presets');
    
    fireEvent.click(screen.getByTestId('share-qr-button'));
    
    await waitFor(() => {
      expect(screen.getByTestId('qr-share-sheet')).toBeInTheDocument();
    });
    
    expect(mockMightier.presets.read).toHaveBeenCalledWith('A');
    expect(mockMightier.qr.encode).toHaveBeenCalled();
  });

  it('opens scan sheet', async () => {
    // Mock getUserMedia
    const mockGetUserMedia = vi.fn().mockResolvedValue({
      getTracks: () => [{ stop: vi.fn() }]
    });
    Object.defineProperty(global.navigator, 'mediaDevices', {
      value: { getUserMedia: mockGetUserMedia },
      configurable: true
    });

    render(<App />);
    await screen.findByText('Local Presets');
    
    fireEvent.click(screen.getByTestId('scan-qr-button'));
    
    await waitFor(() => {
      expect(screen.getByTestId('qr-scan-sheet')).toBeInTheDocument();
    });
    
    expect(mockGetUserMedia).toHaveBeenCalledWith({ video: { facingMode: 'environment' } });
  });

  it('handles image import fallback', async () => {
    const mockPreset = { name: 'Imported Preset' };
    mockMightier.qr.importImage.mockResolvedValue(mockPreset);
    
    render(<App />);
    
    // Open scan sheet
    fireEvent.click(screen.getByTestId('scan-qr-button'));
    
    await waitFor(() => {
      expect(screen.getByTestId('qr-scan-sheet')).toBeInTheDocument();
    });
    
    // Click import
    fireEvent.click(screen.getByTestId('qr-image-import'));
    
    await waitFor(() => {
      expect(mockMightier.qr.importImage).toHaveBeenCalled();
      expect(mockMightier.storage.save).toHaveBeenCalledWith(mockPreset);
    });
  });
});
