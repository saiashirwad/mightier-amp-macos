import SwiftUI
import MightierBLE

struct ConnectionStatusView: View {
    let state: BLEManagerState
    let onStartScan: () -> Void
    let onStopScan: () -> Void
    let onDisconnect: () -> Void
    
    var body: some View {
        HStack {
            switch state {
            case .disconnected(let message), .poweredOn(let message):
                statusText(message, icon: "bluetooth")
                Spacer()
                Button("Scan") {
                    onStartScan()
                }
                .accessibilityIdentifier("ScanButton")
                .accessibilityHint("Scans for nearby Mighty Amp devices")
            case .scanning(let message, _):
                statusText(message, icon: "antenna.radiowaves.left.and.right")
                Spacer()
                ProgressView()
                    .controlSize(.small)
                Button("Stop") {
                    onStopScan()
                }
                .accessibilityIdentifier("StopScanButton")
                .accessibilityHint("Stops scanning for devices")
            case .connecting(let message, _), .discovering(let message, _):
                statusText(message, icon: "bluetooth")
                Spacer()
                ProgressView()
                    .controlSize(.small)
            case .connected(let message, let device):
                statusText("\(message) - \(device.name)", icon: "bluetooth.connected")
                    .foregroundStyle(.green)
                Spacer()
                Button("Disconnect") {
                    onDisconnect()
                }
                .accessibilityIdentifier("DisconnectButton")
                .accessibilityHint("Disconnects from the current device")
            case .unauthorized, .unsupported, .poweredOff, .resetting:
                statusText(state.message, icon: "exclamationmark.triangle")
                    .foregroundStyle(.red)
                Spacer()
            }
        }
        .padding()
        .background(Color(NSColor.controlBackgroundColor))
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color(NSColor.separatorColor), lineWidth: 1)
        )
    }
    
    private func statusText(_ text: String, icon: String) -> some View {
        Label(text, systemImage: icon)
            .font(.subheadline)
    }
}
