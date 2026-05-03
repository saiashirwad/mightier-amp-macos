import SwiftUI
import MightierBLE
import MightierQR

struct ContentView: View {
    @EnvironmentObject private var appModel: AppModel
    @State private var isShowingSaveConfirmation = false
    @State private var isShowingQRShare = false
    @State private var isShowingQRScan = false

    var body: some View {
        NavigationSplitView {
            VStack {
                ConnectionStatusView(
                    state: appModel.bleState,
                    onStartScan: { appModel.startScan() },
                    onStopScan: { appModel.stopScan() },
                    onDisconnect: { appModel.disconnect() }
                )
                .padding()
                
                if case .scanning = appModel.bleState {
                    DeviceListView(devices: appModel.scanResults) { id in
                        appModel.connect(to: id)
                    }
                } else if case .poweredOn = appModel.bleState, !appModel.scanResults.isEmpty {
                    DeviceListView(devices: appModel.scanResults) { id in
                        appModel.connect(to: id)
                    }
                } else {
                    Spacer()
                }

                Divider()

                PresetSidebarView(
                    viewModel: appModel.presetSidebarViewModel,
                    onSaveCurrentPreset: { name, category in appModel.saveCurrentPresetLocally(name: name, category: category) },
                    onLoadPreset: { preset in appModel.loadLocalPreset(preset) }
                )
            }
            .navigationSplitViewColumnWidth(min: 250, ideal: 300, max: 400)
        } detail: {
            switch appModel.bleState {
            case .unauthorized(let msg):
                PermissionRequiredView(message: msg)
            case .unsupported(let msg), .poweredOff(let msg), .resetting(let msg):
                ErrorStateView(message: msg)
            case .connected:
                if let effectsChainViewModel = appModel.effectsChainViewModel {
                    VStack(spacing: 0) {
                        HStack {
                            Spacer()
                            Button {
                                isShowingQRShare = true
                            } label: {
                                Label("Share QR", systemImage: "qrcode")
                            }
                            .accessibilityIdentifier("ShareQRButton")

                            Button {
                                isShowingQRScan = true
                            } label: {
                                Label("Scan QR", systemImage: "qrcode.viewfinder")
                            }
                            .accessibilityIdentifier("ScanQRButton")
                        }
                        .padding(.horizontal)
                        .padding(.vertical, 8)

                        Divider()

                        ChannelSelectorView {
                            isShowingSaveConfirmation = true
                        }
                        
                        Divider()
                        
                        EffectsChainView(viewModel: effectsChainViewModel)
                            .frame(height: 120)
                        
                        Divider()
                        
                        if let selectedSlot = effectsChainViewModel.selectedSlot {
                            ParameterEditorView(viewModel: selectedSlot)
                        } else {
                            Text("Select an effect slot")
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                    }
                    .navigationSplitViewColumnWidth(min: 500, ideal: 600)
                } else {
                    EmptyStateView()
                        .navigationSplitViewColumnWidth(min: 500, ideal: 600)
                }
            default:
                EmptyStateView()
                    .navigationSplitViewColumnWidth(min: 500, ideal: 600)
            }
        }
        .frame(minWidth: 800, minHeight: 600)
        .sheet(isPresented: $isShowingSaveConfirmation) {
            SaveConfirmationView(
                channelName: "A",
                onConfirm: {
                    appModel.saveCurrentPresetLocally()
                    isShowingSaveConfirmation = false
                },
                onCancel: { isShowingSaveConfirmation = false }
            )
        }
        .sheet(isPresented: $isShowingQRShare) {
            if let preset = appModel.effectsChainViewModel?.currentPresetSnapshot() {
                QRShareSheet(preset: preset)
            }
        }
        .sheet(isPresented: $isShowingQRScan) {
            QRScanSheet(
                onImport: { decodedPreset in
                    appModel.loadQRCodePreset(decodedPreset)
                    isShowingQRScan = false
                },
                onCancel: { isShowingQRScan = false }
            )
        }
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("ShowQRShare"))) { _ in
            if appModel.effectsChainViewModel != nil {
                isShowingQRShare = true
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("ImportPreset"))) { _ in
            isShowingQRScan = true
        }
    }
}
