import Foundation
import MightierCore

public struct PresetLoadResult: Sendable {
    public let presets: [StoredPreset]
    public let errors: [PresetStorageError]

    public init(presets: [StoredPreset], errors: [PresetStorageError]) {
        self.presets = presets
        self.errors = errors
    }
}

public enum PresetStorageError: Error, Equatable, Sendable, CustomStringConvertible {
    case corruptedFile(fileName: String, reason: String)
    case invalidFileName(String)

    public var description: String {
        switch self {
        case .corruptedFile(let fileName, let reason):
            "Skipped corrupted preset \(fileName): \(reason)"
        case .invalidFileName(let fileName):
            "Skipped preset with non-UUID filename \(fileName)"
        }
    }
}

public struct PresetStorageService {
    public static let schemaVersion = 1

    private let fileManager: PresetFileManager
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public init(fileManager: PresetFileManager) {
        self.fileManager = fileManager

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        self.encoder = encoder

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        self.decoder = decoder
    }

    public init(applicationSupportRoot: URL? = nil) throws {
        try self.init(fileManager: PresetFileManager(applicationSupportRoot: applicationSupportRoot))
    }

    public var presetsDirectory: URL {
        fileManager.presetsDirectory
    }

    public func loadPresets() -> PresetLoadResult {
        do {
            let urls = try fileManager.presetFileURLs()
            var presets: [StoredPreset] = []
            var errors: [PresetStorageError] = []

            for url in urls {
                guard let id = UUID(uuidString: url.deletingPathExtension().lastPathComponent) else {
                    errors.append(.invalidFileName(url.lastPathComponent))
                    continue
                }

                do {
                    let data = try fileManager.readPresetData(at: url)
                    let envelope = try decoder.decode(PresetStorageEnvelope.self, from: data)
                    presets.append(envelope.storedPreset(fallbackID: id))
                } catch {
                    errors.append(.corruptedFile(fileName: url.lastPathComponent, reason: String(describing: error)))
                }
            }

            return PresetLoadResult(
                presets: presets.sorted { $0.updatedAt > $1.updatedAt },
                errors: errors
            )
        } catch {
            return PresetLoadResult(presets: [], errors: [.corruptedFile(fileName: presetsDirectory.lastPathComponent, reason: String(describing: error))])
        }
    }

    @discardableResult
    public func savePreset(_ preset: Preset, id: UUID? = nil) throws -> StoredPreset {
        let now = Date()
        let result = loadPresets()
        let resolvedID = id ?? preset.uuid.flatMap(UUID.init(uuidString:)) ?? UUID()
        let existing = result.presets.first { $0.id == resolvedID }
        let displayName = Self.sanitizedDisplayName(for: preset)
        let stored = StoredPreset(
            id: resolvedID,
            preset: preset,
            displayName: displayName,
            category: preset.category,
            createdAt: existing?.createdAt ?? now,
            updatedAt: now
        )

        let existingUnknownFields = existing.flatMap { try? loadEnvelope(for: $0.id).unknownFields } ?? [:]
        let envelope = PresetStorageEnvelope(storedPreset: stored, preservingUnknownFields: existingUnknownFields)
        let data = try encoder.encode(envelope)
        try fileManager.writePresetData(data, for: resolvedID)
        return stored
    }

    public func deletePreset(id: UUID) throws {
        try fileManager.deletePresetFile(for: id)
    }

    public func fileURL(for id: UUID) -> URL {
        fileManager.presetFileURL(for: id)
    }

    private func loadEnvelope(for id: UUID) throws -> PresetStorageEnvelope {
        let data = try fileManager.readPresetData(at: fileManager.presetFileURL(for: id))
        return try decoder.decode(PresetStorageEnvelope.self, from: data)
    }

    public static func sanitizedDisplayName(for preset: Preset) -> String {
        sanitizeDisplayName(preset.name)
    }

    public static func sanitizeDisplayName(_ name: String?) -> String {
        let fallback = "Untitled Preset"
        guard let name else { return fallback }

        let invalidScalars = CharacterSet.controlCharacters.union(CharacterSet(charactersIn: "/:"))
        let cleanedScalars = name.unicodeScalars.map { scalar in
            invalidScalars.contains(scalar) ? " " : String(scalar)
        }
        let collapsed = cleanedScalars.joined()
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")

        return collapsed.isEmpty ? fallback : collapsed
    }
}

private struct PresetStorageEnvelope: Codable, Sendable {
    var schemaVersion: Int
    var id: UUID
    var displayName: String
    var category: String?
    var createdAt: Date
    var updatedAt: Date
    var preset: Preset
    var unknownFields: [String: JSONValue]

    private enum CodingKeys: String, CodingKey, CaseIterable {
        case schemaVersion
        case id
        case displayName
        case category
        case createdAt
        case updatedAt
        case preset
    }

    init(storedPreset: StoredPreset, preservingUnknownFields: [String: JSONValue]) {
        self.schemaVersion = PresetStorageService.schemaVersion
        self.id = storedPreset.id
        self.displayName = storedPreset.displayName
        self.category = storedPreset.category
        self.createdAt = storedPreset.createdAt
        self.updatedAt = storedPreset.updatedAt
        self.preset = storedPreset.preset
        self.unknownFields = preservingUnknownFields
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try container.decode(Int.self, forKey: .schemaVersion)
        id = try container.decode(UUID.self, forKey: .id)
        displayName = try container.decode(String.self, forKey: .displayName)
        category = try container.decodeIfPresent(String.self, forKey: .category)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        updatedAt = try container.decode(Date.self, forKey: .updatedAt)
        preset = try container.decode(Preset.self, forKey: .preset)

        let dynamicContainer = try decoder.container(keyedBy: DynamicCodingKey.self)
        let knownKeys = Set(CodingKeys.allCases.map(\.rawValue))
        var decodedUnknownFields: [String: JSONValue] = [:]
        for key in dynamicContainer.allKeys where !knownKeys.contains(key.stringValue) {
            decodedUnknownFields[key.stringValue] = try dynamicContainer.decode(JSONValue.self, forKey: key)
        }
        unknownFields = decodedUnknownFields
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(schemaVersion, forKey: .schemaVersion)
        try container.encode(id, forKey: .id)
        try container.encode(displayName, forKey: .displayName)
        try container.encodeIfPresent(category, forKey: .category)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encode(updatedAt, forKey: .updatedAt)
        try container.encode(preset, forKey: .preset)

        var dynamicContainer = encoder.container(keyedBy: DynamicCodingKey.self)
        for (key, value) in unknownFields.sorted(by: { $0.key < $1.key }) {
            try dynamicContainer.encode(value, forKey: DynamicCodingKey(key))
        }
    }

    func storedPreset(fallbackID: UUID) -> StoredPreset {
        StoredPreset(
            id: id == fallbackID ? id : fallbackID,
            preset: preset,
            displayName: displayName,
            category: category,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }
}

private enum JSONValue: Codable, Equatable, Sendable {
    case string(String)
    case number(Double)
    case bool(Bool)
    case object([String: JSONValue])
    case array([JSONValue])
    case null

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Double.self) {
            self = .number(value)
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode([String: JSONValue].self) {
            self = .object(value)
        } else {
            self = .array(try container.decode([JSONValue].self))
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let value):
            try container.encode(value)
        case .number(let value):
            try container.encode(value)
        case .bool(let value):
            try container.encode(value)
        case .object(let value):
            try container.encode(value)
        case .array(let value):
            try container.encode(value)
        case .null:
            try container.encodeNil()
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
