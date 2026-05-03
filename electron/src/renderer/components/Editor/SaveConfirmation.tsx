import * as React from 'react';

interface SaveConfirmationProps {
  isOpen: boolean;
  onConfirm: () => void;
  onCancel: () => void;
}

export function SaveConfirmation({ isOpen, onConfirm, onCancel }: SaveConfirmationProps) {
  if (!isOpen) return null;

  return (
    <div
      style={{
        position: 'fixed',
        top: 0,
        left: 0,
        right: 0,
        bottom: 0,
        backgroundColor: 'rgba(0, 0, 0, 0.75)',
        backdropFilter: 'blur(4px)',
        display: 'flex',
        alignItems: 'center',
        justifyContent: 'center',
        zIndex: 1000,
        animation: 'fadeIn 0.2s ease-out'
      }}
    >
      <div
        style={{
          background: '#1e212b',
          borderRadius: 16,
          padding: 32,
          maxWidth: 400,
          width: '100%',
          border: '1px solid rgba(255,255,255,0.1)',
          boxShadow: '0 24px 48px rgba(0,0,0,0.4)',
          animation: 'slideUp 0.3s cubic-bezier(0.16, 1, 0.3, 1)'
        }}
      >
        <h2 style={{ margin: '0 0 16px', fontSize: 20, color: 'white' }}>Save Preset?</h2>
        <p style={{ margin: '0 0 32px', color: '#93a4bd', lineHeight: 1.5 }}>
          Are you sure you want to save these settings? This will overwrite the current preset on your device.
        </p>
        
        <div style={{ display: 'flex', gap: 12, justifyContent: 'flex-end' }}>
          <button
            onClick={onCancel}
            style={{
              padding: '10px 20px',
              background: 'transparent',
              border: '1px solid rgba(255,255,255,0.2)',
              color: 'white',
              borderRadius: 8,
              cursor: 'pointer',
              fontWeight: 500
            }}
          >
            Cancel
          </button>
          <button
            data-testid="save-confirmation-button"
            onClick={onConfirm}
            style={{
              padding: '10px 20px',
              background: '#3b82f6',
              border: 'none',
              color: 'white',
              borderRadius: 8,
              cursor: 'pointer',
              fontWeight: 500,
              boxShadow: '0 4px 12px rgba(59, 130, 246, 0.3)'
            }}
          >
            Save
          </button>
        </div>
      </div>
    </div>
  );
}
