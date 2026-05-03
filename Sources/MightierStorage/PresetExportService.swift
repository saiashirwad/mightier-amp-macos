import Foundation
import MightierCore

public struct PresetExportService {
    public static let singlePresetType = "preset-single"
    public static let multiplePresetsType = "preset-multiple"

    private let encoder: JSONEncoder

    public init() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        self.encoder = encoder
    }

    public func exportSinglePreset(_ preset: Preset) throws -> Data {
        try encoder.encode(PresetExport(type: Self.singlePresetType, data: preset))
    }

    public func exportMultiplePresets(_ presets: [Preset]) throws -> Data {
        try encoder.encode(PresetExport(type: Self.multiplePresetsType, data: presets))
    }
}
