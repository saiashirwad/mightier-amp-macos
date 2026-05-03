import * as React from 'react';
import QRCode from 'qrcode';
import type { Preset } from '../../../shared/domain/preset';

interface QRShareSheetProps {
  isOpen: boolean;
  preset: Preset | null;
  onClose: () => void;
}

export function QRShareSheet({ isOpen, preset, onClose }: QRShareSheetProps) {
  const [qrDataUrl, setQrDataUrl] = React.useState<string | null>(null);

  React.useEffect(() => {
    if (isOpen && preset) {
      window.mightier.qr.encode(preset).then(payload => {
        QRCode.toDataURL(payload, { width: 300, margin: 2, color: { dark: '#000000', light: '#ffffff' } })
          .then(setQrDataUrl)
          .catch(console.error);
      }).catch(console.error);
    } else {
      setQrDataUrl(null);
    }
  }, [isOpen, preset]);

  if (!isOpen) return null;

  return (
    <div
      data-testid="qr-share-sheet"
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
          display: 'flex',
          flexDirection: 'column',
          alignItems: 'center',
          animation: 'slideUp 0.3s cubic-bezier(0.16, 1, 0.3, 1)'
        }}
      >
        <h2 style={{ margin: '0 0 16px', fontSize: 20, color: 'white' }}>Share Preset</h2>
        <p style={{ margin: '0 0 24px', color: '#93a4bd', textAlign: 'center', lineHeight: 1.5 }}>
          Scan this QR code with Mightier Amp or a compatible app to share the "{preset?.name || 'preset'}" settings.
        </p>
        
        <div style={{ background: 'white', padding: 16, borderRadius: 12, marginBottom: 32 }}>
          {qrDataUrl ? (
            <img src={qrDataUrl} alt="QR Code" width={268} height={268} style={{ display: 'block' }} />
          ) : (
            <div style={{ width: 268, height: 268, display: 'flex', alignItems: 'center', justifyContent: 'center', color: '#93a4bd' }}>
              Generating...
            </div>
          )}
        </div>
        
        <div style={{ width: '100%', display: 'flex', justifyContent: 'center' }}>
          <button
            onClick={onClose}
            style={{
              padding: '10px 32px',
              background: '#3b82f6',
              border: 'none',
              color: 'white',
              borderRadius: 8,
              cursor: 'pointer',
              fontWeight: 500,
              width: '100%'
            }}
          >
            Done
          </button>
        </div>
      </div>
    </div>
  );
}
