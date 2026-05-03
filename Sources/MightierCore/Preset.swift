public struct Preset: Codable, Equatable, Sendable {
    public let channel: Int
    public let productID: String
    public let version: Int
    public var name: String?
    public var uuid: String?
    public var category: String?
    public var effects: [String: PresetEffect]
    public var inactiveEffects: [String: [PresetEffect]]

    private enum CodingKeys: String, CodingKey {
        case channel
        case productID = "product_id"
        case version
        case name
        case uuid
        case category
        case inactiveEffects
        case gate
        case efx
        case amp
        case cab
        case mod
        case delay
        case reverb
    }

    public init(
        channel: Int,
        productID: String,
        version: Int,
        name: String? = nil,
        uuid: String? = nil,
        category: String? = nil,
        effects: [String: PresetEffect],
        inactiveEffects: [String: [PresetEffect]] = [:]
    ) {
        self.channel = channel
        self.productID = productID
        self.version = version
        self.name = name
        self.uuid = uuid
        self.category = category
        self.effects = effects
        self.inactiveEffects = inactiveEffects
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        channel = try container.decode(Int.self, forKey: .channel)
        productID = try container.decode(String.self, forKey: .productID)
        version = try container.decode(Int.self, forKey: .version)
        name = try container.decodeIfPresent(String.self, forKey: .name)
        uuid = try container.decodeIfPresent(String.self, forKey: .uuid)
        category = try container.decodeIfPresent(String.self, forKey: .category)
        inactiveEffects = try container.decodeIfPresent([String: [PresetEffect]].self, forKey: .inactiveEffects) ?? [:]

        var decodedEffects: [String: PresetEffect] = [:]
        for key in Self.effectCodingKeys {
            if let effect = try container.decodeIfPresent(PresetEffect.self, forKey: key) {
                decodedEffects[key.stringValue] = effect
            }
        }
        effects = decodedEffects
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(channel, forKey: .channel)
        try container.encode(productID, forKey: .productID)
        try container.encode(version, forKey: .version)
        try container.encodeIfPresent(name, forKey: .name)
        try container.encodeIfPresent(uuid, forKey: .uuid)
        try container.encodeIfPresent(category, forKey: .category)
        try container.encode(inactiveEffects, forKey: .inactiveEffects)

        for key in Self.effectCodingKeys {
            if let effect = effects[key.stringValue] {
                try container.encode(effect, forKey: key)
            }
        }
    }

    public func validate(against profile: any DeviceProfile) throws {
        guard channel >= 0, channel < profile.channelsCount else {
            throw ValidationError.invalidEffectSlot(id: channel)
        }

        for slot in profile.effectsChain where effects[slot.keyName] == nil {
            throw ValidationError.invalidEffectSlot(id: slot.id)
        }
    }

    private static let effectCodingKeys: [CodingKeys] = [.gate, .efx, .amp, .cab, .mod, .delay, .reverb]
}

public struct PresetEffect: Codable, Equatable, Sendable {
    public let fxType: Int
    public let enabled: Bool?
    public var parameters: [String: Double]

    private enum CodingKeys: String, CodingKey {
        case fxType = "fx_type"
        case enabled
    }

    public init(fxType: Int, enabled: Bool? = nil, parameters: [String: Double] = [:]) {
        self.fxType = fxType
        self.enabled = enabled
        self.parameters = parameters
    }

    public init(from decoder: Decoder) throws {
        let keyed = try decoder.container(keyedBy: DynamicCodingKey.self)
        fxType = try keyed.decode(Int.self, forKey: DynamicCodingKey("fx_type"))
        enabled = try keyed.decodeIfPresent(Bool.self, forKey: DynamicCodingKey("enabled"))

        var decodedParameters: [String: Double] = [:]
        for key in keyed.allKeys where key.stringValue != "fx_type" && key.stringValue != "enabled" {
            if let doubleValue = try? keyed.decode(Double.self, forKey: key) {
                decodedParameters[key.stringValue] = doubleValue
            } else if let intValue = try? keyed.decode(Int.self, forKey: key) {
                decodedParameters[key.stringValue] = Double(intValue)
            }
        }
        parameters = decodedParameters
    }

    public func encode(to encoder: Encoder) throws {
        var keyed = encoder.container(keyedBy: DynamicCodingKey.self)
        try keyed.encode(fxType, forKey: DynamicCodingKey("fx_type"))
        try keyed.encodeIfPresent(enabled, forKey: DynamicCodingKey("enabled"))
        for (handle, value) in parameters.sorted(by: { $0.key < $1.key }) {
            try keyed.encode(value, forKey: DynamicCodingKey(handle))
        }
    }
}

private struct DynamicCodingKey: CodingKey {
    let stringValue: String
    let intValue: Int?

    init(_ stringValue: String) {
        self.stringValue = stringValue
        self.intValue = nil
    }

    init?(stringValue: String) {
        self.init(stringValue)
    }

    init?(intValue: Int) {
        self.stringValue = String(intValue)
        self.intValue = intValue
    }
}
