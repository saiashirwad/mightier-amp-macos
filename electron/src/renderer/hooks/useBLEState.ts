import { useState, useEffect } from 'react';
import type { ConnectionState, DeviceRef, EventPayloadByType } from '../../shared/protocol/types';

export function useBLEState() {
  const [connectionState, setConnectionState] = useState<ConnectionState>('disconnected');
  const [devices, setDevices] = useState<Array<DeviceRef & { rssi: number; serviceUUIDs: string[]; isConnectable?: boolean }>>([]);

  useEffect(() => {
    if (!window.mightier || typeof window.mightier.on !== 'function') {
      return;
    }

    const unsubscribeState = window.mightier.on('connection.state', (payload: EventPayloadByType['connection.state']) => {
      setConnectionState(payload.state);
    });

    const unsubscribeDevices = window.mightier.on('scan.result', (device: EventPayloadByType['scan.result']) => {
      setDevices((prev) => [...prev, device]);
    });

    return () => {
      unsubscribeState?.();
      unsubscribeDevices?.();
    };
  }, []);

  return { connectionState, devices };
}
