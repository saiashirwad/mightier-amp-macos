import Combine
import Foundation
import MightierBLE
import MightierCore
import MightierQR
import MightierStorage
import CoreBluetooth

@MainActor
final class AppModel: ObservableObject {
    @Published var bleState: BLEManagerState = .disconnected(message: "Initializing")
    @Published var scanResults: [BLEDeviceScanResult] = []
    
    @Published var effectsChainViewModel: EffectsChainViewModel?
    @Published var storageErrorMessage: String?
    let presetSidebarViewModel: PresetSidebarViewModel

    private let bleManager: BLEManager
    private var cancellables = Set<AnyCancellable>()
    
    init(presetSidebarViewModel: PresetSidebarViewModel = PresetSidebarViewModel()) {
        self.presetSidebarViewModel = presetSidebarViewModel
        let centralManager = CoreBluetoothCentralManager(queue: .main)
        self.bleManager = BLEManager(central: centralManager)
        
        self.bleManager.onStateChange = { [weak self] state in
            DispatchQueue.main.async {
                self?.handleStateChange(state)
            }
        }
        self.bleState = self.bleManager.state
    }
    
    func startScan() {
        bleManager.startScan()
    }
    
    func stopScan() {
        bleManager.stopScan()
    }
    
    func connect(to id: UUID) {
        bleManager.connect(to: id)
    }
    
    func disconnect() {
        bleManager.disconnect()
    }
    
    private func handleStateChange(_ state: BLEManagerState) {
        self.bleState = state
        self.scanResults = bleManager.scanResults
        
        if case .connected = state {
            // For now, create a dummy profile to show the UI
            let profile = MightyAirProfile()
            let preset = Preset(
                channel: 0,
                productID: profile.identity.productStringID,
                version: 1,
                name: "Clean",
                category: "Local",
                effects: profile.effectsChain.reduce(into: [:]) { effects, slot in
                    effects[slot.keyName] = PresetEffect(fxType: 0, enabled: true)
                }
            )
            self.effectsChainViewModel = EffectsChainViewModel(
                profile: profile,
                initialPreset: preset,
                midiManager: nil
            )
        } else if case .disconnected = state {
            self.effectsChainViewModel = nil
        }
    }

    func saveCurrentPresetLocally(name: String? = nil, category: String? = nil) {
        guard var preset = effectsChainViewModel?.currentPresetSnapshot() else { return }
        if let name, !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            preset.name = name
        }
        if let category, !category.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            preset.category = category
        }
        presetSidebarViewModel.saveCurrentPresetReportingError(preset)
    }

    func loadLocalPreset(_ storedPreset: StoredPreset) {
        let profile = MightyAirProfile()
        effectsChainViewModel = EffectsChainViewModel(
            profile: profile,
            initialPreset: storedPreset.preset,
            midiManager: nil
        )
    }

    func loadQRCodePreset(_ decodedPreset: QRDecodedPreset) {
        let profile = MightyAirProfile()
        effectsChainViewModel = EffectsChainViewModel(
            profile: profile,
            initialPreset: decodedPreset.preset,
            midiManager: nil
        )
        presetSidebarViewModel.saveCurrentPresetReportingError(decodedPreset.preset)
    }
}
