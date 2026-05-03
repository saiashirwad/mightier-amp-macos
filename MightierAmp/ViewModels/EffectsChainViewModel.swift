import Foundation
import Combine
import MightierCore
import MightierBLE

@MainActor
public final class EffectsChainViewModel: ObservableObject {
    @Published public private(set) var slots: [EffectSlotViewModel] = []
    @Published public var selectedSlot: EffectSlotViewModel?
    
    private let profile: DeviceProfile
    private let midiManager: MIDIManager?
    private var preset: Preset
    
    public init(profile: DeviceProfile, initialPreset: Preset, midiManager: MIDIManager? = nil) {
        self.profile = profile
        self.preset = initialPreset
        self.midiManager = midiManager
        
        self.buildSlots()
        self.selectedSlot = self.slots.first
    }

    public func currentPresetSnapshot() -> Preset {
        preset
    }
    
    private func buildSlots() {
        self.slots = profile.effectsChain.map { slot in
            let definitions = profile.effectDefinitionsBySlot[slot.id] ?? []
            let presetEffect = preset.effects[slot.keyName]
            
            guard let initialDefinition = definitions.first(where: { $0.id == presetEffect?.fxType }) ?? definitions.first else {
                preconditionFailure("Missing effect definitions for slot \(slot.id)")
            }
            let initialEnabled = presetEffect?.enabled ?? true
            let initialParameterValues = presetEffect?.parameters ?? [:]
            
            return EffectSlotViewModel(
                slot: slot,
                availableDefinitions: definitions,
                initialDefinition: initialDefinition,
                initialEnabled: initialEnabled,
                initialParameterValues: initialParameterValues,
                switchAction: { [weak self] targetSlot, newDef in
                    self?.handleTypeSwitch(slot: targetSlot, newDefinition: newDef)
                },
                toggleAction: { [weak self] targetSlot, enabled in
                    self?.handleToggle(slot: targetSlot, enabled: enabled)
                },
                parameterCommitAction: { [weak self] targetSlot, def, param, value in
                    self?.handleParameterCommit(slot: targetSlot, definition: def, parameter: param, value: value)
                }
            )
        }
    }
    
    private func handleTypeSwitch(slot: EffectSlot, newDefinition: EffectDefinition) {
        let oldEffect = preset.effects[slot.keyName]
        let effect = PresetEffect(fxType: newDefinition.id, enabled: oldEffect?.enabled, parameters: [:])
        preset.effects[slot.keyName] = effect
    }
    
    private func handleToggle(slot: EffectSlot, enabled: Bool) {
        let oldEffect = preset.effects[slot.keyName]
        let effect = PresetEffect(fxType: oldEffect?.fxType ?? 0, enabled: enabled, parameters: oldEffect?.parameters ?? [:])
        preset.effects[slot.keyName] = effect
    }
    
    private func handleParameterCommit(slot: EffectSlot, definition: EffectDefinition, parameter: EffectParameter, value: Double) {
        guard let midiCC = parameter.midiCC else { return }
        
        do {
            try parameter.validate(value)
            
            var effect = preset.effects[slot.keyName] ?? PresetEffect(fxType: definition.id)
            effect.parameters[parameter.handle] = value
            preset.effects[slot.keyName] = effect
            
            let message = try CCMessage.ui(controlNumber: midiCC, value: value, sourceRange: parameter.range)
            midiManager?.send(message)
        } catch {}
    }
}
