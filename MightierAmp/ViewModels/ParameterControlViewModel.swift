import Foundation
import Combine
import MightierCore

@MainActor
public final class ParameterControlViewModel: ObservableObject, Identifiable {
    nonisolated public let id = UUID()
    public let parameter: EffectParameter
    @Published public var value: Double
    
    private let commitAction: (EffectParameter, Double) -> Void
    
    public init(
        parameter: EffectParameter,
        initialValue: Double,
        commitAction: @escaping (EffectParameter, Double) -> Void
    ) {
        self.parameter = parameter
        self.value = initialValue
        self.commitAction = commitAction
    }
    
    public func dragEnded() {
        commitAction(parameter, value)
    }
}
