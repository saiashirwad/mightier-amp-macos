import * as React from 'react';
import type { ChannelID } from '../../../shared/protocol/types';

interface ChannelSelectorProps {
  selectedChannel: ChannelID;
  onSelectChannel: (channel: ChannelID) => void;
}

const CHANNELS: ChannelID[] = ['A', 'B', 'C', 'D'];

export function ChannelSelector({ selectedChannel, onSelectChannel }: ChannelSelectorProps) {
  const handleSelect = async (channel: ChannelID) => {
    onSelectChannel(channel);
    if (window.mightier?.channel?.select) {
      await window.mightier.channel.select(channel);
    }
  };

  return (
    <div style={{ display: 'flex', gap: 12, marginBottom: 24 }}>
      {CHANNELS.map((channel) => (
        <button
          key={channel}
          data-testid={`channel-${channel}`}
          onClick={() => handleSelect(channel)}
          style={{
            flex: 1,
            padding: '16px',
            background: selectedChannel === channel ? '#3b82f6' : 'rgba(255,255,255,0.05)',
            color: selectedChannel === channel ? 'white' : '#93a4bd',
            border: '1px solid',
            borderColor: selectedChannel === channel ? '#60a5fa' : 'rgba(255,255,255,0.1)',
            borderRadius: 12,
            cursor: 'pointer',
            fontWeight: 600,
            fontSize: 18,
            transition: 'all 0.2s ease',
            boxShadow: selectedChannel === channel ? '0 4px 12px rgba(59, 130, 246, 0.3)' : 'none'
          }}
        >
          {channel}
        </button>
      ))}
    </div>
  );
}
