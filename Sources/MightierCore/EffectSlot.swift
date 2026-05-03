public enum EffectSlotKind: String, Codable, CaseIterable, Sendable {
    case gate = "Gate"
    case efx = "EFX"
    case amp = "Amp"
    case cabinet = "Cabinet"
    case modulation = "Modulation"
    case delay = "Delay"
    case reverb = "Reverb"
    case compressor = "Compressor"
    case eq = "EQ"
}

public struct EffectSlot: Codable, Equatable, Identifiable, Sendable {
    public let id: Int
    public let kind: EffectSlotKind
    public let keyName: String
    public let isSwitchable: Bool

    public init(id: Int, kind: EffectSlotKind, keyName: String, isSwitchable: Bool) {
        self.id = id
        self.kind = kind
        self.keyName = keyName
        self.isSwitchable = isSwitchable
    }
}
