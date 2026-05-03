import * as React from 'react';
import { useBLEState } from './hooks/useBLEState';
import { ConnectionStatus } from './components/Connection/ConnectionStatus';
import { DeviceList } from './components/Connection/DeviceList';
import { ChannelSelector } from './components/Channel/ChannelSelector';
import { EffectsChain } from './components/Effects/EffectsChain';
import { ParameterEditor } from './components/Editor/ParameterEditor';
import { SaveConfirmation } from './components/Editor/SaveConfirmation';
import { PresetSidebar } from './components/Presets/PresetSidebar';
import { useEffectsChain } from './hooks/useEffectsChain';
import { useQRShare } from './hooks/useQRShare';
import { useQRScan } from './hooks/useQRScan';
import { QRShareSheet } from './components/QR/QRShareSheet';
import { QRScanSheet } from './components/QR/QRScanSheet';
import type { ChannelID } from '../shared/protocol/types';
import type { Preset } from '../shared/domain/preset';
import './styles.css';

export function App() {
  const { connectionState } = useBLEState();
  const [selectedChannel, setSelectedChannel] = React.useState<ChannelID>('A');
  const [isSaveModalOpen, setIsSaveModalOpen] = React.useState(false);
  
  const {
    slots,
    selectedSlotId,
    currentEffect,
    availableEffects,
    slotEffects,
    slotEnabled,
    selectSlot,
    selectEffect,
    toggleSlot
  } = useEffectsChain();

  const handlePresetImported = React.useCallback(async (preset: Preset) => {
    // Basic handoff to storage: just save it
    try {
      await window.mightier.storage.save(preset);
      console.log('Imported preset saved!');
    } catch (e) {
      console.error('Failed to save imported preset', e);
    }
  }, []);

  const { isShareOpen, presetToShare, sharePreset, closeShare } = useQRShare();
  const { isScanOpen, error: scanError, openScan, closeScan, handleDecoded, setError: setScanError } = useQRScan(handlePresetImported);

  const handleSave = () => {
    setIsSaveModalOpen(true);
  };

  const handleConfirmSave = async () => {
    setIsSaveModalOpen(false);
    console.log('Saving preset...');
  };

  const handleShareClick = async () => {
    try {
      // Fake getting the current preset for sharing
      const currentPreset = await window.mightier.presets.read(selectedChannel) as Preset;
      if (currentPreset) {
        sharePreset(currentPreset);
      }
    } catch (e) {
      console.error('Could not get preset to share', e);
    }
  };

  return (
    <div className="app-shell">
      <div className="sidebar" style={{ display: 'flex', flexDirection: 'column' }}>
        <ConnectionStatus />
        <DeviceList />
        <div style={{ flex: 1, minHeight: 0 }}>
          <PresetSidebar />
        </div>
      </div>
      
      <div className="workspace">
        {connectionState === 'connected' ? (
          <div style={{ maxWidth: 960, margin: '0 auto' }}>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start' }}>
              <div style={{ flex: 1 }}>
                <ChannelSelector 
                  selectedChannel={selectedChannel} 
                  onSelectChannel={setSelectedChannel} 
                />
              </div>
              <div style={{ display: 'flex', gap: 12, marginLeft: 24 }}>
                <button
                  data-testid="scan-qr-button"
                  onClick={openScan}
                  style={{
                    padding: '16px 24px',
                    background: 'rgba(255,255,255,0.05)',
                    border: '1px solid rgba(255,255,255,0.1)',
                    color: 'white',
                    borderRadius: 12,
                    cursor: 'pointer',
                    fontWeight: 600,
                    fontSize: 16
                  }}
                >
                  Scan QR
                </button>
                <button
                  data-testid="share-qr-button"
                  onClick={handleShareClick}
                  style={{
                    padding: '16px 24px',
                    background: 'rgba(255,255,255,0.05)',
                    border: '1px solid rgba(255,255,255,0.1)',
                    color: 'white',
                    borderRadius: 12,
                    cursor: 'pointer',
                    fontWeight: 600,
                    fontSize: 16
                  }}
                >
                  Share QR
                </button>
                <button
                  onClick={handleSave}
                  style={{
                    padding: '16px 24px',
                    background: 'rgba(255,255,255,0.05)',
                    border: '1px solid rgba(255,255,255,0.1)',
                    color: 'white',
                    borderRadius: 12,
                    cursor: 'pointer',
                    fontWeight: 600,
                    fontSize: 16
                  }}
                >
                  Save
                </button>
              </div>
            </div>
            
            <EffectsChain
              slots={slots}
              selectedSlotId={selectedSlotId}
              slotEffects={slotEffects}
              slotEnabled={slotEnabled}
              availableEffects={availableEffects}
              currentEffectId={currentEffect?.id ?? -1}
              onSelectSlot={selectSlot}
              onToggleSlot={toggleSlot}
              onSelectEffect={selectEffect}
            />
            
            {currentEffect && (
              <ParameterEditor effect={currentEffect} />
            )}
            
            <SaveConfirmation
              isOpen={isSaveModalOpen}
              onConfirm={handleConfirmSave}
              onCancel={() => setIsSaveModalOpen(false)}
            />
          </div>
        ) : (
          <div 
            data-testid="editor-empty-state"
            style={{ 
              display: 'flex', 
              flexDirection: 'column',
              gap: 24,
              alignItems: 'center', 
              justifyContent: 'center', 
              height: '100%',
              color: '#93a4bd',
              fontSize: 18
            }}
          >
            <div>Connect a device to edit parameters</div>
            <button
              data-testid="scan-qr-button"
              onClick={openScan}
              style={{
                padding: '16px 24px',
                background: '#3b82f6',
                border: 'none',
                color: 'white',
                borderRadius: 12,
                cursor: 'pointer',
                fontWeight: 600,
                fontSize: 16,
                boxShadow: '0 4px 12px rgba(59, 130, 246, 0.3)'
              }}
            >
              Scan QR
            </button>
          </div>
        )}
      </div>

      <QRShareSheet 
        isOpen={isShareOpen}
        preset={presetToShare}
        onClose={closeShare}
      />

      <QRScanSheet
        isOpen={isScanOpen}
        onClose={closeScan}
        onDecode={handleDecoded}
        onPresetImported={handlePresetImported}
        error={scanError}
        setError={setScanError}
      />
    </div>
  );
}
