import * as React from 'react';
import jsQR from 'jsqr';
import { QRImageImporter } from './QRImageImporter';
import type { Preset } from '../../../shared/domain/preset';

interface QRScanSheetProps {
  isOpen: boolean;
  onClose: () => void;
  onDecode: (payload: string) => void;
  onPresetImported: (preset: Preset) => void;
  error: string | null;
  setError: (error: string | null) => void;
}

export function QRScanSheet({ isOpen, onClose, onDecode, onPresetImported, error, setError }: QRScanSheetProps) {
  const videoRef = React.useRef<HTMLVideoElement>(null);
  const [hasCamera, setHasCamera] = React.useState<boolean | null>(null);

  React.useEffect(() => {
    let stream: MediaStream | null = null;
    let requestFrameId: number;

    const startCamera = async () => {
      try {
        stream = await navigator.mediaDevices.getUserMedia({ video: { facingMode: 'environment' } });
        if (videoRef.current) {
          videoRef.current.srcObject = stream;
          videoRef.current.setAttribute('playsinline', 'true');
          videoRef.current.play();
          setHasCamera(true);
          requestFrameId = requestAnimationFrame(tick);
        }
      } catch (err) {
        console.error('Camera access failed:', err);
        setHasCamera(false);
        setError('Camera access denied or unavailable.');
      }
    };

    const tick = () => {
      if (videoRef.current && videoRef.current.readyState === videoRef.current.HAVE_ENOUGH_DATA) {
        const canvas = document.createElement('canvas');
        canvas.width = videoRef.current.videoWidth;
        canvas.height = videoRef.current.videoHeight;
        const ctx = canvas.getContext('2d');
        
        if (ctx) {
          ctx.drawImage(videoRef.current, 0, 0, canvas.width, canvas.height);
          const imageData = ctx.getImageData(0, 0, canvas.width, canvas.height);
          const code = jsQR(imageData.data, imageData.width, imageData.height, {
            inversionAttempts: 'dontInvert',
          });
          
          if (code) {
            onDecode(code.data);
            return;
          }
        }
      }
      requestFrameId = requestAnimationFrame(tick);
    };

    if (isOpen) {
      startCamera();
    }

    return () => {
      if (stream) {
        stream.getTracks().forEach(track => track.stop());
      }
      cancelAnimationFrame(requestFrameId);
    };
  }, [isOpen, onDecode, setError]);

  if (!isOpen) return null;

  return (
    <div
      data-testid="qr-scan-sheet"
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
          maxWidth: 500,
          width: '100%',
          border: '1px solid rgba(255,255,255,0.1)',
          boxShadow: '0 24px 48px rgba(0,0,0,0.4)',
          display: 'flex',
          flexDirection: 'column',
          alignItems: 'center',
          animation: 'slideUp 0.3s cubic-bezier(0.16, 1, 0.3, 1)'
        }}
      >
        <h2 style={{ margin: '0 0 16px', fontSize: 20, color: 'white' }}>Scan QR Code</h2>
        
        <div style={{ position: 'relative', width: 300, height: 300, background: '#000', borderRadius: 12, overflow: 'hidden', marginBottom: 24, border: '2px solid rgba(255,255,255,0.1)' }}>
          <video
            ref={videoRef}
            style={{ width: '100%', height: '100%', objectFit: 'cover' }}
          />
          {hasCamera === false && (
            <div style={{ position: 'absolute', top: 0, left: 0, right: 0, bottom: 0, display: 'flex', alignItems: 'center', justifyContent: 'center', color: '#93a4bd', textAlign: 'center', padding: 20 }}>
              Camera not available.
            </div>
          )}
        </div>

        {error && (
          <div style={{ color: '#ef4444', marginBottom: 16, textAlign: 'center' }}>
            {error}
          </div>
        )}

        <div style={{ display: 'flex', gap: 12, justifyContent: 'center', width: '100%' }}>
          <button
            onClick={onClose}
            style={{
              padding: '10px 20px',
              background: 'transparent',
              border: '1px solid rgba(255,255,255,0.2)',
              color: 'white',
              borderRadius: 8,
              cursor: 'pointer',
              fontWeight: 500,
              flex: 1
            }}
          >
            Cancel
          </button>
          
          <div style={{ flex: 1 }}>
            <QRImageImporter 
              onPresetImported={onPresetImported}
              onError={setError}
            />
          </div>
        </div>
      </div>
    </div>
  );
}
