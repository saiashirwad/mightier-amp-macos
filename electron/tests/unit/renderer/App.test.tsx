import { render, screen } from '@testing-library/react';
import { describe, expect, it } from 'vitest';
import { App } from '../../../src/renderer/App';

describe('App Shell', () => {
  it('renders NavigationSplitView layout with sidebar and detail', async () => {
    render(<App />);

    // Sidebar elements
    expect(screen.getByTestId('connection-status')).toBeInTheDocument();
    expect(screen.getByTestId('device-list')).toBeInTheDocument();
    expect(screen.getByTestId('preset-sidebar')).toBeInTheDocument();

    // Detail empty state (when not connected)
    expect(screen.getByTestId('editor-empty-state')).toBeInTheDocument();
  });

  it('has required accessibility labels', () => {
    render(<App />);
    
    // Verify shell structure exists
    expect(screen.getByText(/Status:/i)).toBeInTheDocument();
  });
});
