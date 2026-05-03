import Foundation
import MightierCore
import Testing
@testable import MightierStorage

@Suite struct MightierStorageTests {
    @Test func writeReadAndDeletePresetsInTemporaryApplicationSupportRoot() throws {
        let root = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let service = try PresetStorageService(applicationSupportRoot: root)
        let id = UUID()

        let saved = try service.savePreset(Self.preset(name: "Edge Clean", category: "User"), id: id)
        let reloaded = service.loadPresets()

        #expect(reloaded.errors.isEmpty)
        #expect(reloaded.presets.map(\.id) == [saved.id])
        #expect(reloaded.presets.first?.displayName == "Edge Clean")
        #expect(reloaded.presets.first?.category == "User")
        #expect(FileManager.default.fileExists(atPath: service.fileURL(for: id).path))

        try service.deletePreset(id: id)
        #expect(service.loadPresets().presets.isEmpty)
        #expect(!FileManager.default.fileExists(atPath: service.fileURL(for: id).path))
    }

    @Test func filenamesAreUUIDBasedAndDisplayNamesAreSanitized() throws {
        let root = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let service = try PresetStorageService(applicationSupportRoot: root)
        let id = UUID()
        let originalName = "  Lead/Boost\nPreset: One  "

        let saved = try service.savePreset(Self.preset(name: originalName), id: id)
        let fileURL = service.fileURL(for: id)

        #expect(fileURL.lastPathComponent == "\(id.uuidString).json")
        #expect(fileURL.lastPathComponent != "Lead/Boost Preset One.json")
        #expect(saved.displayName == "Lead Boost Preset One")
        #expect(saved.preset.name == originalName)
    }

    @Test func corruptedJSONIsSkippedAndSurfacedAsRecoverableError() throws {
        let root = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let service = try PresetStorageService(applicationSupportRoot: root)
        let validID = UUID()
        let corruptID = UUID()

        let valid = try service.savePreset(Self.preset(name: "Valid Preset"), id: validID)
        let corruptURL = service.fileURL(for: corruptID)
        try Data("{ not valid json".utf8).write(to: corruptURL)

        let result = service.loadPresets()

        #expect(result.presets.map(\.id) == [valid.id])
        #expect(result.presets.first?.displayName == "Valid Preset")
        #expect(result.errors.count == 1)
        #expect(result.errors.first?.description.contains(corruptID.uuidString) == true)
    }

    @Test func searchFilterMatchesPresetNamesCaseInsensitively() {
        let now = Date()
        let presets = [
            StoredPreset(id: UUID(), preset: Self.preset(name: "Clean Room"), displayName: "Clean Room", createdAt: now, updatedAt: now),
            StoredPreset(id: UUID(), preset: Self.preset(name: "High Gain"), displayName: "High Gain", createdAt: now, updatedAt: now)
        ]

        let filtered = PresetSearchFilter(query: "clean").apply(to: presets)

        #expect(filtered.map(\.displayName) == ["Clean Room"])
        #expect(PresetSearchFilter(query: " GAIN ").apply(to: presets).map(\.displayName) == ["High Gain"])
        #expect(PresetSearchFilter(query: "").apply(to: presets).count == 2)
    }

    @Test func presetsPersistAcrossServiceReloads() throws {
        let root = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let firstService = try PresetStorageService(applicationSupportRoot: root)
        let id = UUID()

        let saved = try firstService.savePreset(Self.preset(name: "Reloaded Preset"), id: id)
        let secondService = try PresetStorageService(applicationSupportRoot: root)

        let reloaded = secondService.loadPresets()
        #expect(reloaded.errors.isEmpty)
        #expect(reloaded.presets.map(\.id) == [saved.id])
        #expect(reloaded.presets.first?.displayName == "Reloaded Preset")
    }

    @Test func unknownEnvelopeFieldsArePreservedOnOverwrite() throws {
        let root = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let service = try PresetStorageService(applicationSupportRoot: root)
        let id = UUID()

        try service.savePreset(Self.preset(name: "Original"), id: id)
        let fileURL = service.fileURL(for: id)
        var json = try String(contentsOf: fileURL, encoding: .utf8)
        json = json.replacingOccurrences(of: "\n}", with: ",\n  \"futureField\" : {\n    \"nested\" : true\n  }\n}")
        try Data(json.utf8).write(to: fileURL)

        try service.savePreset(Self.preset(name: "Updated"), id: id)
        let overwritten = try String(contentsOf: fileURL, encoding: .utf8)

        #expect(overwritten.contains("futureField"))
        #expect(overwritten.contains("nested"))
    }

    @Test func exportSinglePresetUsesFlutterWrapperAndReimportsEquivalentPreset() throws {
        let preset = Self.preset(name: "Flutter Single", category: "User")
        let data = try PresetExportService().exportSinglePreset(preset)
        let object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])

        #expect(object["type"] as? String == "preset-single")
        #expect(object["data"] is [String: Any])
        let exportedPreset = try #require(object["data"] as? [String: Any])
        #expect(exportedPreset["inactiveEffects"] is [String: Any])

        let preview = try PresetImportService().previewImport(from: data)
        #expect(preview.format == .single)
        #expect(preview.presets == [preset])
    }

    @Test func exportMultiplePresetsUsesFlutterWrapperAndReimportsEquivalentPresets() throws {
        let presets = [
            Self.preset(name: "Clean Pair", category: "User"),
            Self.preset(name: "Lead Pair", category: "Stage")
        ]
        let data = try PresetExportService().exportMultiplePresets(presets)
        let object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])

        #expect(object["type"] as? String == "preset-multiple")
        #expect((object["data"] as? [[String: Any]])?.count == 2)

        let preview = try PresetImportService().previewImport(from: data)
        #expect(preview.format == .multiple)
        #expect(preview.presets == presets)
    }

    @Test func importSinglePresetFromFlutterCompatibleJSON() throws {
        let json = """
        { "type": "preset-single", "data": \(Self.presetJSONObject(name: "Imported Single", category: "Live")) }
        """

        let preview = try PresetImportService().previewImport(from: Data(json.utf8))

        #expect(preview.format == .single)
        #expect(preview.presets.map(\.name) == ["Imported Single"])
        #expect(preview.presets.first?.category == "Live")
    }

    @Test func importMultiplePresetsFromFlutterCompatibleJSON() throws {
        let json = """
        {
          "type": "preset-multiple",
          "data": [
            \(Self.presetJSONObject(name: "Imported Clean", category: "User")),
            \(Self.presetJSONObject(name: "Imported Lead", category: "Stage"))
          ]
        }
        """

        let preview = try PresetImportService().previewImport(from: Data(json.utf8))

        #expect(preview.format == .multiple)
        #expect(preview.presets.map(\.name) == ["Imported Clean", "Imported Lead"])
        #expect(preview.presets.map(\.category) == ["User", "Stage"])
    }

    @Test func importLocalLibraryEnvelopeAssignsCategoryAndCanInsertAfterConfirmation() throws {
        let root = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let storage = try PresetStorageService(applicationSupportRoot: root)
        let json = """
        {
          "Version": 2,
          "Categories": [
            {
              "name": "Library",
              "uuid": "category-1",
              "presets": [\(Self.presetJSONObject(name: "Envelope Preset", category: nil))]
            }
          ]
        }
        """

        let preview = try PresetImportService().previewImport(from: Data(json.utf8))
        #expect(storage.loadPresets().presets.isEmpty)

        let inserted = try PresetImportService().insert(preview, into: storage)

        #expect(preview.format == .localLibraryEnvelope)
        #expect(preview.presets.first?.category == "Library")
        #expect(inserted.map(\.displayName) == ["Envelope Preset"])
        #expect(storage.loadPresets().presets.map(\.displayName) == ["Envelope Preset"])
    }

    @Test func missingProductIDFallsBackToMightyPlugAir() throws {
        let json = """
        { "type": "preset-single", "data": \(Self.presetJSONObject(name: "Legacy Preset", category: "Legacy", includeProductID: false)) }
        """

        let preview = try PresetImportService().previewImport(from: Data(json.utf8))

        #expect(preview.presets.first?.productID == "mighty_plug_air")
    }

    @Test func invalidJSONIsRejectedWithUserFriendlyError() {
        Self.expectImportError(.invalidJSON) {
            _ = try PresetImportService().previewImport(from: Data("{ not json".utf8))
        }
    }

    @Test func oversizedImportsAreRejectedBeforeParsing() {
        let data = Data(repeating: UInt8(ascii: " "), count: PresetImportService.maximumImportByteCount + 1)

        Self.expectImportError(.importTooLarge(maximumBytes: PresetImportService.maximumImportByteCount)) {
            _ = try PresetImportService().previewImport(from: data)
        }
    }

    @Test func excessivePresetCountsAreRejected() {
        let preset = Self.presetJSONObject(name: "Many", category: "Bulk")
        let json = """
        { "type": "preset-multiple", "data": [\(Array(repeating: preset, count: PresetImportService.maximumPresetCount + 1).joined(separator: ","))] }
        """

        Self.expectImportError(.tooManyPresets(maximum: PresetImportService.maximumPresetCount)) {
            _ = try PresetImportService().previewImport(from: Data(json.utf8))
        }
    }

    @Test func hostileErrorDetailsAreSanitizedAndTruncated() {
        let hostileType = String(repeating: "x", count: 240) + "\n\u{0007}"
        let error = PresetImportError.unsupportedFormat(hostileType)

        #expect(!error.description.contains("\n"))
        #expect(!error.description.contains("\u{0007}"))
        #expect(error.description.count < 230)
    }

    @Test func malformedDataIsRejected() {
        let json = """
        { "type": "preset-single", "data": { "channel": 0, "product_id": "mighty_plug_air", "version": 1, "name": "Missing Effects" } }
        """

        Self.expectImportErrorMatching(.malformedData) {
            _ = try PresetImportService().previewImport(from: Data(json.utf8))
        }
    }

    @Test func wrongTypeMissingDataUnsupportedProductAndCanceledDialogAreRejected() {
        Self.expectImportError(.unsupportedFormat("Unknown type: preset-unknown.")) {
            _ = try PresetImportService().previewImport(from: Data("{ \"type\": \"preset-unknown\", \"data\": {} }".utf8))
        }

        Self.expectImportError(.missingData("preset-single requires an object data value.")) {
            _ = try PresetImportService().previewImport(from: Data("{ \"type\": \"preset-single\" }".utf8))
        }

        let unsupportedProduct = """
        { "type": "preset-single", "data": \(Self.presetJSONObject(name: "Wrong Device", category: "User", productID: "mighty_space_station")) }
        """
        Self.expectImportError(.unsupportedProduct("mighty_space_station")) {
            _ = try PresetImportService().previewImport(from: Data(unsupportedProduct.utf8))
        }

        Self.expectImportError(.userCancelled) {
            _ = try PresetImportService().previewImport(from: .cancelled)
        }
    }

    private static func temporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private static func preset(name: String, category: String? = nil) -> Preset {
        Preset(
            channel: 0,
            productID: "mighty_plug_air",
            version: 1,
            name: name,
            category: category,
            effects: [
                "gate": PresetEffect(fxType: 0, enabled: true, parameters: ["threshold": 42.0]),
                "efx": PresetEffect(fxType: 0, enabled: true),
                "amp": PresetEffect(fxType: 0, enabled: true),
                "cab": PresetEffect(fxType: 0, enabled: true),
                "mod": PresetEffect(fxType: 0, enabled: true),
                "delay": PresetEffect(fxType: 0, enabled: true),
                "reverb": PresetEffect(fxType: 0, enabled: true)
            ]
        )
    }

    private static func presetJSONObject(
        name: String,
        category: String?,
        includeProductID: Bool = true,
        productID: String = "mighty_plug_air"
    ) -> String {
        let categoryLine = category.map { "\"category\": \"\($0)\"," } ?? ""
        let productLine = includeProductID ? "\"product_id\": \"\(productID)\"," : ""
        return """
        {
          "channel": 0,
          \(productLine)
          "version": 1,
          "name": "\(name)",
          \(categoryLine)
          "gate": { "fx_type": 0, "enabled": true, "threshold": 42 },
          "efx": { "fx_type": 0, "enabled": true },
          "amp": { "fx_type": 0, "enabled": true },
          "cab": { "fx_type": 0, "enabled": true },
          "mod": { "fx_type": 0, "enabled": true },
          "delay": { "fx_type": 0, "enabled": true },
          "reverb": { "fx_type": 0, "enabled": true }
        }
        """
    }

    private static func expectImportError(_ expected: PresetImportError, action: () throws -> Void) {
        do {
            try action()
            Issue.record("Expected import error \(expected)")
        } catch let error as PresetImportError {
            #expect(error == expected)
        } catch {
            Issue.record("Expected PresetImportError, got \(error)")
        }
    }

    private static func expectImportErrorMatching(_ expectedCase: PresetImportErrorCase, action: () throws -> Void) {
        do {
            try action()
            Issue.record("Expected import error case \(expectedCase)")
        } catch let error as PresetImportError {
            switch (expectedCase, error) {
            case (.malformedData, .malformedData):
                break
            default:
                Issue.record("Expected import error case \(expectedCase), got \(error)")
            }
        } catch {
            Issue.record("Expected PresetImportError, got \(error)")
        }
    }

    private enum PresetImportErrorCase {
        case malformedData
    }
}
