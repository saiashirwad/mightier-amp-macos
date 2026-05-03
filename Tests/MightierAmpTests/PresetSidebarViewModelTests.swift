import Foundation
import MightierCore
import MightierStorage
import Testing
@testable import MightierAmp

@MainActor
@Suite struct PresetSidebarViewModelTests {
    @Test func savedPresetAppearsAfterSimulatedAppModelReload() throws {
        let root = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let firstStorage = try PresetStorageService(applicationSupportRoot: root)
        let firstViewModel = PresetSidebarViewModel(storageService: firstStorage)

        let saved = try firstViewModel.saveCurrentPreset(Self.preset(name: "Session Clean"))
        let secondStorage = try PresetStorageService(applicationSupportRoot: root)
        let reloadedViewModel = PresetSidebarViewModel(storageService: secondStorage)

        #expect(reloadedViewModel.presets.map(\.id) == [saved.id])
        #expect(reloadedViewModel.presets.first?.displayName == "Session Clean")
    }

    @Test func sidebarSearchAndDeleteUseStorageService() throws {
        let root = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let storage = try PresetStorageService(applicationSupportRoot: root)
        let viewModel = PresetSidebarViewModel(storageService: storage)

        let clean = try viewModel.saveCurrentPreset(Self.preset(name: "Clean Room"))
        _ = try viewModel.saveCurrentPreset(Self.preset(name: "Lead Stack"))
        viewModel.searchText = "clean"

        #expect(viewModel.filteredPresets.map(\.id) == [clean.id])

        try viewModel.deletePreset(id: clean.id)
        #expect(viewModel.filteredPresets.isEmpty)
        #expect(!FileManager.default.fileExists(atPath: storage.fileURL(for: clean.id).path))
    }

    @Test func importPreviewAppearsBeforeLibraryInsertion() throws {
        let root = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let storage = try PresetStorageService(applicationSupportRoot: root)
        let viewModel = PresetSidebarViewModel(storageService: storage)
        let importFile = root.appendingPathComponent("import.json")
        try PresetExportService().exportSinglePreset(Self.preset(name: "Preview First")).write(to: importFile)
        let adapter = PresetFileDialogAdapter(
            openPresetFile: { .selected(importFile) },
            savePresetFile: { _ in .cancelled }
        )

        viewModel.beginImport(using: adapter)

        #expect(viewModel.importPreview?.displayNames == ["Preview First"])
        #expect(storage.loadPresets().presets.isEmpty)

        viewModel.confirmImportPreview()

        #expect(viewModel.importPreview == nil)
        #expect(storage.loadPresets().presets.map(\.displayName) == ["Preview First"])
    }

    @Test func saveCurrentPresetPersistsCategoryMetadataAcrossReload() throws {
        let root = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let storage = try PresetStorageService(applicationSupportRoot: root)
        let viewModel = PresetSidebarViewModel(storageService: storage)
        var preset = Self.preset(name: "Ambient Pad")
        preset.category = "Ambient"

        let saved = try viewModel.saveCurrentPreset(preset)
        let reloadedViewModel = PresetSidebarViewModel(storageService: try PresetStorageService(applicationSupportRoot: root))

        #expect(reloadedViewModel.presets.map(\.id) == [saved.id])
        #expect(reloadedViewModel.presets.first?.category == "Ambient")
    }

    @Test func exportSelectedPresetWritesFlutterJSONAndCancelIsSilent() throws {
        let root = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let storage = try PresetStorageService(applicationSupportRoot: root)
        let viewModel = PresetSidebarViewModel(storageService: storage)
        let saved = try viewModel.saveCurrentPreset(Self.preset(name: "Export Me"))
        let exportURL = root.appendingPathComponent("export.json")
        let exportAdapter = PresetFileDialogAdapter(
            openPresetFile: { .cancelled },
            savePresetFile: { _ in .selected(exportURL) }
        )
        viewModel.selectPreset(id: saved.id)

        viewModel.exportSelectedPreset(using: exportAdapter)

        let object = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: exportURL)) as? [String: Any])
        #expect(object["type"] as? String == "preset-single")
        #expect(viewModel.exportErrorMessage == nil)

        let cancelAdapter = PresetFileDialogAdapter(
            openPresetFile: { .cancelled },
            savePresetFile: { _ in .cancelled }
        )
        viewModel.exportSelectedPreset(using: cancelAdapter)
        #expect(viewModel.exportErrorMessage == nil)
    }

    private static func temporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private static func preset(name: String) -> Preset {
        Preset(
            channel: 0,
            productID: "mighty_plug_air",
            version: 1,
            name: name,
            category: "User",
            effects: [
                "gate": PresetEffect(fxType: 0, enabled: true),
                "efx": PresetEffect(fxType: 0, enabled: true),
                "amp": PresetEffect(fxType: 0, enabled: true),
                "cab": PresetEffect(fxType: 0, enabled: true),
                "mod": PresetEffect(fxType: 0, enabled: true),
                "delay": PresetEffect(fxType: 0, enabled: true),
                "reverb": PresetEffect(fxType: 0, enabled: true)
            ]
        )
    }
}
