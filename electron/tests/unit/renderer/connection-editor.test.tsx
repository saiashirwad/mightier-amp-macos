import { render, screen, fireEvent, waitFor, act } from '@testing-library/react';
import { vi } from 'vitest';
import * as React from 'react';
import { App } from '../../../src/renderer/App';
import type { MightierApi } from '../../../src/shared/types';
import type { EventPayloadByType, EventType } from '../../../src/shared/protocol/types';

describe('Connection and Editor', () => {
  let mockApi: unknown;
  let eventListeners: Record<string, Function[]> = {};

  beforeEach(() => {
    eventListeners = {};
    
    mockApi = {
      scan: {
        start: vi.fn(),
        stop: vi.fn()
      },
      connect: vi.fn(),
      disconnect: vi.fn(),
      parameters: {
        commit: vi.fn()
      },
      channel: {
        select: vi.fn()
      },
      on: vi.fn((event: EventType, callback: Function) => {
        if (!eventListeners[event]) eventListeners[event] = [];
        eventListeners[event]!.push(callback);
        return () => {
          eventListeners[event] = eventListeners[event]!.filter(cb => cb !== callback);
        };
      })
    };

    Object.defineProperty(window, 'mightier', {
      value: mockApi,
      writable: true
    });
  });

  const emitEvent = <T extends EventType>(event: T, payload: EventPayloadByType[T]) => {
    act(() => {
      if (eventListeners[event]) {
        eventListeners[event]!.forEach(cb => cb(payload));
      }
    });
  };

  it('shows connection status and allows scanning', async () => {
    render(<App />);
    
    expect(screen.getByTestId('connection-status')).toBeInTheDocument();
    
    const scanButton = screen.getByTestId('scan-button');
    fireEvent.click(scanButton);
    
    expect(window.mightier.scan.start).toHaveBeenCalled();
  });

  it('renders device list when scan results arrive', async () => {
    render(<App />);
    
    emitEvent('scan.result', { id: 'device-1', name: 'NUX MIGHTY AIR', rssi: -50, serviceUUIDs: [] });
    
    await waitFor(() => {
      expect(screen.getByTestId('connect-device-NUX MIGHTY AIR')).toBeInTheDocument();
    });
    
    fireEvent.click(screen.getByTestId('connect-device-NUX MIGHTY AIR'));
    expect(window.mightier.connect).toHaveBeenCalledWith('device-1');
  });

  it('renders editor when connected', async () => {
    render(<App />);
    
    emitEvent('connection.state', { state: 'connected', message: 'Connected' });
    
    await waitFor(() => {
      expect(screen.getByTestId('channel-A')).toBeInTheDocument();
      expect(screen.getByTestId('effects-chain')).toBeInTheDocument();
    });

    // Change channel
    fireEvent.click(screen.getByTestId('channel-B'));
    expect(window.mightier.channel.select).toHaveBeenCalledWith('B');
  });

  it('commits parameter on drag end', async () => {
    render(<App />);
    emitEvent('connection.state', { state: 'connected', message: 'Connected' });
    
    await waitFor(() => {
      expect(screen.getByTestId('effects-chain')).toBeInTheDocument();
    });
    
    // Select Amp slot
    fireEvent.click(screen.getByTestId('slot-2'));
    
    const slider = await screen.findByTestId('parameter-gain-slider');
    
    // Change value
    fireEvent.change(slider, { target: { value: '75' } });
    
    // Drag end
    fireEvent.mouseUp(slider);
    
    expect(window.mightier.parameters.commit).toHaveBeenCalledWith(2, 'gain', 75);
  });
});
