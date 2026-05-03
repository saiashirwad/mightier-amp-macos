public struct EffectDefinition: Codable, Equatable, Identifiable, Sendable {
    public let id: Int
    public let slotID: Int
    public let name: String
    public let parameters: [EffectParameter]

    public init(id: Int, slotID: Int, name: String, parameters: [EffectParameter] = []) {
        self.id = id
        self.slotID = slotID
        self.name = name
        self.parameters = parameters
    }
}
