import Foundation
import MightierCore

public enum PresetImportFormat: String, Sendable {
    case single
    case multiple
    case localLibraryEnvelope
}

public struct PresetImportPreview: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let format: PresetImportFormat
    public var presets: [Preset]

    public init(id: UUID = UUID(), format: PresetImportFormat, presets: [Preset]) {
        self.id = id
        self.format = format
        self.presets = presets
    }

    public var presetCount: Int { presets.count }

    public var displayNames: [String] {
        presets.map { PresetStorageService.sanitizedDisplayName(for: $0) }
    }
}

public enum PresetImportError: Error, Equatable, Sendable, CustomStringConvertible, LocalizedError {
    case userCancelled
    case importTooLarge(maximumBytes: Int)
    case invalidJSON
    case unsupportedFormat(String)
    case missingData(String)
    case malformedData(String)
    case unsupportedProduct(String)
    case tooManyPresets(maximum: Int)

    public var description: String { errorDescription ?? "Import failed." }

    public var errorDescription: String? {
        switch self {
        case .userCancelled:
            "Import canceled."
        case .importTooLarge(let maximumBytes):
            "The selected file is too large. Choose a preset JSON file smaller than \(maximumBytes / 1_000_000) MB."
        case .invalidJSON:
            "The selected file is not valid JSON."
        case .unsupportedFormat(let detail):
            "Unsupported preset file format. \(Self.sanitizedDetail(detail))"
        case .missingData(let detail):
            "The preset file is missing required data. \(Self.sanitizedDetail(detail))"
        case .malformedData(let detail):
            "The preset file is malformed. \(Self.sanitizedDetail(detail))"
        case .unsupportedProduct(let productID):
            "This preset targets an unsupported product: \(Self.sanitizedDetail(productID))."
        case .tooManyPresets(let maximum):
            "The selected file contains too many presets. Import up to \(maximum) presets at a time."
        }
    }

    private static func sanitizedDetail(_ detail: String) -> String {
        let scalars = detail.unicodeScalars.map { scalar in
            CharacterSet.controlCharacters.contains(scalar) ? " " : String(scalar)
        }
        let cleaned = scalars.joined().split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        let limit = 160
        guard cleaned.count > limit else { return cleaned }
        return String(cleaned.prefix(limit)) + "..."
    }
}

public struct PresetImportService {
    public static let fallbackProductID = "mighty_plug_air"
    public static let maximumImportByteCount = 5_000_000
    public static let maximumPresetCount = 256

    private let decoder: JSONDecoder
    private let supportedProfile: any DeviceProfile

    public init(supportedProfile: any DeviceProfile = MightyAirProfile()) {
        self.decoder = JSONDecoder()
        self.supportedProfile = supportedProfile
    }

    public func previewImport(from dialogResult: PresetFileDialogResult) throws -> PresetImportPreview? {
        switch dialogResult {
        case .cancelled:
            throw PresetImportError.userCancelled
        case .selected(let url):
            if let fileSize = try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? NSNumber,
               fileSize.intValue > Self.maximumImportByteCount {
                throw PresetImportError.importTooLarge(maximumBytes: Self.maximumImportByteCount)
            }
            let data = try Data(contentsOf: url)
            return try previewImport(from: data)
        }
    }

    public func previewImport(from data: Data) throws -> PresetImportPreview {
        guard data.count <= Self.maximumImportByteCount else {
            throw PresetImportError.importTooLarge(maximumBytes: Self.maximumImportByteCount)
        }
        let root = try parseJSONObject(from: data)
        guard var object = root as? [String: Any] else {
            throw PresetImportError.unsupportedFormat("Expected a top-level JSON object.")
        }

        if let type = object["type"] as? String {
            return try previewWrapper(object: &object, type: type)
        }

        if object["Version"] != nil || object["Categories"] != nil {
            return try previewEnvelope(object: &object)
        }

        throw PresetImportError.unsupportedFormat("Expected preset-single, preset-multiple, or Version/Categories.")
    }

    @discardableResult
    public func insert(_ preview: PresetImportPreview, into storageService: PresetStorageService) throws -> [StoredPreset] {
        try preview.presets.map { try storageService.savePreset($0) }
    }

    private func previewWrapper(object: inout [String: Any], type: String) throws -> PresetImportPreview {
        switch type {
        case PresetExportService.singlePresetType:
            guard var presetObject = object["data"] as? [String: Any] else {
                throw PresetImportError.missingData("preset-single requires an object data value.")
            }
            normalizePresetObject(&presetObject, category: presetObject["category"] as? String)
            let preset = try decodePreset(from: presetObject)
            try validate([preset])
            return PresetImportPreview(format: .single, presets: [preset])

        case PresetExportService.multiplePresetsType:
            guard var presetObjects = object["data"] as? [[String: Any]] else {
                throw PresetImportError.missingData("preset-multiple requires an array data value.")
            }
            let presets = try presetObjects.indices.map { index -> Preset in
                normalizePresetObject(&presetObjects[index], category: presetObjects[index]["category"] as? String)
                return try decodePreset(from: presetObjects[index])
            }
            try validatePresetCount(presets.count)
            try validate(presets)
            return PresetImportPreview(format: .multiple, presets: presets)

        default:
            throw PresetImportError.unsupportedFormat("Unknown type: \(type).")
        }
    }

    private func previewEnvelope(object: inout [String: Any]) throws -> PresetImportPreview {
        guard let version = object["Version"] as? Int else {
            throw PresetImportError.missingData("Local library envelope requires Version.")
        }
        guard version == PresetEnvelope.supportedStorageVersion else {
            throw PresetImportError.unsupportedFormat("Storage version \(version) is not supported.")
        }
        guard var categories = object["Categories"] as? [[String: Any]], !categories.isEmpty else {
            throw PresetImportError.missingData("Local library envelope requires non-empty Categories.")
        }

        for categoryIndex in categories.indices {
            let categoryName = categories[categoryIndex]["name"] as? String
            guard var presets = categories[categoryIndex]["presets"] as? [[String: Any]] else {
                throw PresetImportError.malformedData("Each category requires a presets array.")
            }
            for presetIndex in presets.indices {
                normalizePresetObject(&presets[presetIndex], category: categoryName)
            }
            categories[categoryIndex]["presets"] = presets
        }
        object["Categories"] = categories

        let data = try serializeJSONObject(object)
        let envelope: PresetEnvelope
        do {
            envelope = try decoder.decode(PresetEnvelope.self, from: data)
        } catch {
            throw PresetImportError.malformedData(String(describing: error))
        }

        var presets: [Preset] = []
        for category in envelope.categories {
            for var preset in category.presets {
                if preset.category == nil {
                    preset.category = category.name
                }
                presets.append(preset)
            }
        }
        try validatePresetCount(presets.count)
        try validate(presets)
        return PresetImportPreview(format: .localLibraryEnvelope, presets: presets)
    }

    private func decodePreset(from object: [String: Any]) throws -> Preset {
        let data = try serializeJSONObject(object)
        do {
            return try decoder.decode(Preset.self, from: data)
        } catch {
            throw PresetImportError.malformedData(String(describing: error))
        }
    }

    private func validate(_ presets: [Preset]) throws {
        guard !presets.isEmpty else {
            throw PresetImportError.missingData("No presets were found.")
        }
        for preset in presets {
            guard preset.productID == supportedProfile.identity.productStringID else {
                throw PresetImportError.unsupportedProduct(preset.productID)
            }
            do {
                try preset.validate(against: supportedProfile)
            } catch {
                throw PresetImportError.malformedData(String(describing: error))
            }
        }
    }

    private func validatePresetCount(_ count: Int) throws {
        guard count <= Self.maximumPresetCount else {
            throw PresetImportError.tooManyPresets(maximum: Self.maximumPresetCount)
        }
    }

    private func normalizePresetObject(_ object: inout [String: Any], category: String?) {
        if object["product_id"] == nil {
            object["product_id"] = Self.fallbackProductID
        }
        if object["category"] == nil, let category {
            object["category"] = category
        }
    }

    private func parseJSONObject(from data: Data) throws -> Any {
        do {
            return try JSONSerialization.jsonObject(with: data)
        } catch {
            throw PresetImportError.invalidJSON
        }
    }

    private func serializeJSONObject(_ object: Any) throws -> Data {
        guard JSONSerialization.isValidJSONObject(object) else {
            throw PresetImportError.malformedData("JSON contains values that cannot be encoded.")
        }
        return try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
    }
}
