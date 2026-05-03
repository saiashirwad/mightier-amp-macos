public struct PresetEnvelope: Codable, Equatable, Sendable {
    public static let supportedStorageVersion = 2
    public let version: Int
    public var categories: [PresetCategory]

    private enum CodingKeys: String, CodingKey {
        case version = "Version"
        case categories = "Categories"
    }

    public init(version: Int = Self.supportedStorageVersion, categories: [PresetCategory]) {
        self.version = version
        self.categories = categories
    }

    public func validate(against profile: any DeviceProfile) throws {
        guard version == Self.supportedStorageVersion else {
            throw ValidationError.unsupportedStorageVersion(version)
        }
        guard !categories.isEmpty else {
            throw ValidationError.emptyCategories
        }
        for category in categories {
            for preset in category.presets {
                try preset.validate(against: profile)
            }
        }
    }
}

public struct PresetCategory: Codable, Equatable, Sendable {
    public let name: String
    public let uuid: String?
    public var presets: [Preset]

    public init(name: String, uuid: String? = nil, presets: [Preset]) {
        self.name = name
        self.uuid = uuid
        self.presets = presets
    }
}

public struct PresetExport<T: Codable & Equatable & Sendable>: Codable, Equatable, Sendable {
    public let type: String
    public let data: T

    public init(type: String, data: T) {
        self.type = type
        self.data = data
    }
}
