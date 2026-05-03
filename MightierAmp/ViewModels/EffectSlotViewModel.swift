import Foundation
import Combine
import MightierCore

@MainActor
public final class EffectSlotViewModel: ObservableObject, Identifiable {
    public let slot: EffectSlot
    public let availableDefinitions: [EffectDefinition]
    
    @Published public private(set) var currentDefinition: EffectDefinition
    @Published public var isEnabled: Bool {
        didSet {
            if isEnabled != oldValue {
                toggleAction(slot, isEnabled)
            }
        }
    }
    
    @Published public private(set) var parameters: [ParameterControlViewModel] = []
    
    private let switchAction: (EffectSlot, EffectDefinition) throws -> Void
    private let toggleAction: (EffectSlot, Bool) -> Void
    private let parameterCommitAction: (EffectSlot, EffectDefinition, EffectParameter, Double) -> Void
    
    public nonisolated var id: Int { slot.id }
    
    public init(
        slot: EffectSlot,
        availableDefinitions: [EffectDefinition],
        initialDefinition: EffectDefinition,
        initialEnabled: Bool,
        initialParameterValues: [String: Double],
        switchAction: @escaping (EffectSlot, EffectDefinition) throws -> Void,
        toggleAction: @escaping (EffectSlot, Bool) -> Void,
        parameterCommitAction: @escaping (EffectSlot, EffectDefinition, EffectParameter, Double) -> Void
    ) {
        self.slot = slot
        self.availableDefinitions = availableDefinitions
        self.currentDefinition = initialDefinition
        self.isEnabled = initialEnabled
        self.switchAction = switchAction
        self.toggleAction = toggleAction
        self.parameterCommitAction = parameterCommitAction
        
        self.rebuildParameters(values: initialParameterValues)
    }
    
    public func switchType(to definition: EffectDefinition) throws {
        guard slot.isSwitchable else {
            throw ValidationError.invalidEffectSlot(id: slot.id)
        }
        guard availableDefinitions.contains(where: { $0.id == definition.id }) else {
            throw ValidationError.invalidEffectSlot(id: slot.id)
        }
        
        try switchAction(slot, definition)
        self.currentDefinition = definition
        
        var defaultValues: [String: Double] = [:]
        for param in definition.parameters {
            defaultValues[param.handle] = param.defaultValue
        }
        self.rebuildParameters(values: defaultValues)
    }
    
    private func rebuildParameters(values: [String: Double]) {
        self.parameters = currentDefinition.parameters.map { param in
            let initialValue = values[param.handle] ?? param.defaultValue
            return ParameterControlViewModel(
                parameter: param,
                initialValue: initialValue
            ) { [weak self] p, v in
                guard let self = self else { return }
                self.parameterCommitAction(self.slot, self.currentDefinition, p, v)
            }
        }
    }
}
