import * as React from 'react';
import { useBLEState } from './hooks/useBLEState';
import './styles.css';

export function App() {
  const { connectionState } = useBLEState();

  return (
    <div className="app-container" style={{ display: 'flex', height: '100vh' }}>
      <div className="sidebar" style={{ width: '300px', borderRight: '1px solid #ccc' }}>
        <div data-testid="connection-status">Status: {connectionState}</div>
        <div data-testid="device-list">Devices...</div>
        <div data-testid="preset-sidebar">Presets...</div>
      </div>
      <div className="detail" style={{ flex: 1, padding: '20px' }}>
        {connectionState === 'connected' ? (
          <div>Editor</div>
        ) : (
          <div data-testid="editor-empty-state">Please connect a device</div>
        )}
      </div>
    </div>
  );
}
