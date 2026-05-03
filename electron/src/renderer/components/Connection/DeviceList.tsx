import * as React from 'react';
import { useBLEState } from '../../hooks/useBLEState';

export function DeviceList() {
  const { devices, connectionState } = useBLEState();

  const handleConnect = async (deviceId: string) => {
    if (window.mightier?.connect) {
      await window.mightier.connect(deviceId);
    }
  };

  if (connectionState === 'connected') {
    return null;
  }

  return (
    <div className="status-card" style={{ marginTop: 24 }} data-testid="device-list">
      <div className="eyebrow">Discovered Devices</div>
      <div style={{ marginTop: 12, display: 'flex', flexDirection: 'column', gap: 8 }}>
        {devices.length === 0 ? (
          <div style={{ color: '#93a4bd', fontSize: 14 }}>No devices found. Make sure your device is powered on.</div>
        ) : (
          devices.map((device, i) => (
            <div
              key={`${device.id}-${i}`}
              style={{
                display: 'flex',
                justifyContent: 'space-between',
                alignItems: 'center',
                padding: 12,
                background: 'rgba(0,0,0,0.2)',
                borderRadius: 8,
                border: '1px solid rgba(255,255,255,0.05)'
              }}
            >
              <div>
                <div style={{ fontWeight: 600 }}>{device.name}</div>
                <div style={{ fontSize: 12, color: '#93a4bd', marginTop: 4 }}>RSSI: {device.rssi} dBm</div>
              </div>
              <button
                data-testid={`connect-device-${device.name}`}
                onClick={() => handleConnect(device.id)}
                disabled={connectionState === 'connecting'}
                style={{
                  background: '#3b82f6',
                  color: 'white',
                  border: 'none',
                  padding: '8px 16px',
                  borderRadius: 6,
                  cursor: connectionState === 'connecting' ? 'not-allowed' : 'pointer',
                  fontWeight: 600,
                  opacity: connectionState === 'connecting' ? 0.5 : 1
                }}
              >
                Connect
              </button>
            </div>
          ))
        )}
      </div>
    </div>
  );
}
