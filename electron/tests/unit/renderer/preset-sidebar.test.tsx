import { describe, it, expect, vi, beforeEach } from 'vitest';
import { render, screen, fireEvent, waitFor } from '@testing-library/react';
import { PresetSidebar } from '../../../src/renderer/components/Presets/PresetSidebar';
import type { StoredPreset } from '../../../src/shared/storage/types';
import React from 'react';

const mockPresets: StoredPreset[] = [
  {
    id: '1',
    displayName: 'Clean Tone',
    category: 'Clean',
    updatedAt: '2023-01-01T12:00:00.000Z',
    createdAt: '2023-01-01T12:00:00.000Z',
    preset: {} as any
  },
  {
    id: '2',
    displayName: 'Metal Lead',
    category: 'High Gain',
    updatedAt: '2023-01-02T12:00:00.000Z',
    createdAt: '2023-01-02T12:00:00.000Z',
    preset: {} as any
  }
];

describe('PresetSidebar', () => {
  beforeEach(() => {
    vi.resetAllMocks();
    vi.stubGlobal('mightier', {
      storage: {
        list: vi.fn().mockResolvedValue(mockPresets),
        search: vi.fn().mockResolvedValue([mockPresets[1]]),
        previewImport: vi.fn(),
        importPreview: vi.fn(),
        exportPresets: vi.fn(),
        save: vi.fn(),
        delete: vi.fn()
      }
    });
  });

  it('renders presets from storage', async () => {
    render(<PresetSidebar />);
    
    await waitFor(() => {
      expect(screen.getByText('Clean Tone')).toBeInTheDocument();
      expect(screen.getByText('Metal Lead')).toBeInTheDocument();
    });
    
    expect((window as any).mightier.storage.list).toHaveBeenCalled();
  });

  it('allows searching presets', async () => {
    render(<PresetSidebar />);
    
    await waitFor(() => expect(screen.getByText('Clean Tone')).toBeInTheDocument());
    
    const searchInput = screen.getByPlaceholderText('Search presets');
    fireEvent.change(searchInput, { target: { value: 'Metal' } });
    
    await waitFor(() => {
      expect((window as any).mightier.storage.search).toHaveBeenCalledWith('Metal');
    });
  });

  it('can trigger import', async () => {
    const previewData = {
      id: 'preview-1',
      format: 'single',
      presets: [],
      presetCount: 1,
      displayNames: ['Imported Tone']
    };
    (window as any).mightier.storage.previewImport.mockResolvedValue(previewData);
    
    render(<PresetSidebar />);
    
    const importBtn = screen.getByTestId('import-preset-button');
    fireEvent.click(importBtn);
    
    await waitFor(() => {
      expect(screen.getByTestId('import-preview-sheet')).toBeInTheDocument();
      expect(screen.getByText('Imported Tone')).toBeInTheDocument();
    });
  });

  it('can trigger export for all', async () => {
    render(<PresetSidebar />);
    
    await waitFor(() => expect(screen.getByText('Clean Tone')).toBeInTheDocument());
    
    const exportAllBtn = screen.getByTestId('export-all-button');
    fireEvent.click(exportAllBtn);
    
    await waitFor(() => {
      expect((window as any).mightier.storage.exportPresets).toHaveBeenCalledWith(['1', '2']);
    });
  });

  it('can trigger export for selected', async () => {
    render(<PresetSidebar />);
    
    await waitFor(() => expect(screen.getByText('Clean Tone')).toBeInTheDocument());
    
    const presetItem = screen.getByTestId('preset-item-1');
    fireEvent.click(presetItem);
    
    const exportSelectedBtn = screen.getByTestId('export-selected-button');
    fireEvent.click(exportSelectedBtn);
    
    await waitFor(() => {
      expect((window as any).mightier.storage.exportPresets).toHaveBeenCalledWith(['1']);
    });
  });

  it('can delete a preset', async () => {
    render(<PresetSidebar />);
    
    await waitFor(() => expect(screen.getByText('Clean Tone')).toBeInTheDocument());
    
    const presetItem = screen.getByTestId('preset-item-1');
    const deleteBtn = presetItem.querySelector('[data-testid="delete-preset-button"]')!;
    
    fireEvent.click(deleteBtn);
    
    await waitFor(() => {
      expect((window as any).mightier.storage.delete).toHaveBeenCalledWith('1');
      expect((window as any).mightier.storage.list).toHaveBeenCalledTimes(2);
    });
  });
});
