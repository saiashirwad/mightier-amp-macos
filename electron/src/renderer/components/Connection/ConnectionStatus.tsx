import * as React from 'react';
import { useBLEState } from '../../hooks/useBLEState';

export function ConnectionStatus() {
  const { connectionState } = useBLEState();

  const handleScan = async () => {
    if (window.mightier?.scan?.start) {
      await window.mightier.scan.start();
    }
  };

  const handleStop = async () => {
    if (window.mightier?.scan?.stop) {
      await window.mightier.scan.stop();
    }
  };

  const handleDisconnect = async () => {
    if (window.mightier?.disconnect) {
      await window.mightier.disconnect();
    }
  };

  return (
    <div className="status-card" data-testid="connection-status">
      <div className="eyebrow">Connection Status</div>
      <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginTop: 12 }}>
        <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
          <div
            style={{
              width: 12,
              height: 12,
              borderRadius: '50%',
              backgroundColor: connectionState === 'connected' ? '#10b981' : connectionState === 'scanning' ? '#3b82f6' : '#ef4444'
            }}
          />
          <span style={{ textTransform: 'capitalize', fontWeight: 500 }}>{connectionState}</span>
        </div>
        <div style={{ display: 'flex', gap: 8 }}>
          {connectionState === 'disconnected' && (
            <button data-testid="scan-button" onClick={handleScan} style={buttonStyle}>
              Scan
            </button>
          )}
          {connectionState === 'scanning' && (
            <button data-testid="stop-scan-button" onClick={handleStop} style={buttonStyle}>
              Stop
            </button>
          )}
          {connectionState === 'connected' && (
            <button data-testid="disconnect-button" onClick={handleDisconnect} style={buttonStyle}>
              Disconnect
            </button>
          )}
        </div>
      </div>
    </div>
  );
}

const buttonStyle: React.CSSProperties = {
  background: '#2d3240',
  border: '1px solid rgba(255,255,255,0.1)',
  color: 'white',
  padding: '6px 12px',
  borderRadius: 6,
  cursor: 'pointer',
  fontWeight: 500,
  fontSize: 14
};
