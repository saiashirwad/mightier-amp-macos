import SwiftUI
import MightierBLE

struct DeviceListView: View {
    let devices: [BLEDeviceScanResult]
    let onConnect: (UUID) -> Void
    
    var body: some View {
        List(devices, id: \.id) { device in
            HStack {
                VStack(alignment: .leading) {
                    Text(device.name)
                        .font(.headline)
                        .accessibilityIdentifier("DeviceName_\(device.id.uuidString)")
                    Text(device.id.uuidString)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("DeviceId_\(device.id.uuidString)")
                }
                Spacer()
                Text("\(device.rssi) dBm")
                    .foregroundStyle(.secondary)
                    .font(.caption.monospacedDigit())
                    .accessibilityIdentifier("DeviceRSSI_\(device.id.uuidString)")
                Button("Connect") {
                    onConnect(device.id)
                }
                .accessibilityIdentifier("ConnectButton_\(device.id.uuidString)")
            }
            .padding(.vertical, 4)
        }
        .listStyle(.inset)
        .accessibilityIdentifier("DeviceList")
    }
}
