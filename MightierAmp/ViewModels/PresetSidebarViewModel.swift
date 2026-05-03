import Foundation
import MightierCore
import MightierStorage

@MainActor
public final class PresetSidebarViewModel: ObservableObject {
    @Published public private(set) var presets: [StoredPreset] = []
    @Published public private(set) var loadErrors: [PresetStorageError] = []
    @Published public private(set) var selectedPresetID: UUID?
    @Published public private(set) var importPreview: PresetImportPreview?
    @Published public private(set) var importErrorMessage: String?
    @Published public private(set) var exportErrorMessage: String?
    @Published public private(set) var storageErrorMessage: String?
    @Published public private(set) var statusMessage: String?
    @Published public var searchText = ""

    private let storageService: PresetStorageService?
    private let importService: PresetImportService
    private let exportService: PresetExportService

    public init(
        storageService: PresetStorageService? = nil,
        importService: PresetImportService = PresetImportService(),
        exportService: PresetExportService = PresetExportService()
    ) {
        if let storageService {
            self.storageService = storageService
        } else {
            do {
                self.storageService = try PresetStorageService()
            } catch {
                self.storageService = nil
                self.storageErrorMessage = "Could not open local preset storage: \(error.localizedDescription)"
            }
        }
        self.importService = importService
        self.exportService = exportService
        reload()
    }

    public var filteredPresets: [StoredPreset] {
        PresetSearchFilter(query: searchText).apply(to: presets)
    }

    public func reload() {
        guard let storageService else { return }
        let result = storageService.loadPresets()
        presets = result.presets
        loadErrors = result.errors
        if let selectedPresetID, !presets.contains(where: { $0.id == selectedPresetID }) {
            self.selectedPresetID = nil
        }
    }

    @discardableResult
    public func saveCurrentPreset(_ preset: Preset) throws -> StoredPreset {
        guard let storageService else { throw PresetSidebarStorageError.storageUnavailable }
        let saved = try storageService.savePreset(preset)
        storageErrorMessage = nil
        selectedPresetID = saved.id
        reload()
        return saved
    }

    public func deletePreset(id: UUID) throws {
        guard let storageService else { throw PresetSidebarStorageError.storageUnavailable }
        try storageService.deletePreset(id: id)
        storageErrorMessage = nil
        if selectedPresetID == id {
            selectedPresetID = nil
        }
        reload()
    }

    public func saveCurrentPresetReportingError(_ preset: Preset) {
        do {
            let saved = try saveCurrentPreset(preset)
            statusMessage = "Saved \(saved.displayName)."
        } catch {
            storageErrorMessage = "Could not save preset: \(error.localizedDescription)"
        }
    }

    public func deletePresetReportingError(id: UUID) {
        do {
            try deletePreset(id: id)
            statusMessage = "Deleted preset."
        } catch {
            storageErrorMessage = "Could not delete preset: \(error.localizedDescription)"
        }
    }

    public func selectPreset(id: UUID) {
        selectedPresetID = id
    }

    public func preset(id: UUID) -> StoredPreset? {
        presets.first { $0.id == id }
    }

    public var canExportSelectedPreset: Bool {
        selectedPresetID != nil && presets.contains { $0.id == selectedPresetID }
    }

    public var canExportAllPresets: Bool {
        !presets.isEmpty
    }

    public func beginImport(using dialogAdapter: PresetFileDialogAdapter = .live) {
        do {
            importPreview = try importService.previewImport(from: dialogAdapter.openPresetFile())
            statusMessage = nil
        } catch PresetImportError.userCancelled {
            statusMessage = nil
        } catch let error as PresetImportError {
            importErrorMessage = error.description
        } catch {
            importErrorMessage = "Could not import presets: \(error.localizedDescription)"
        }
    }

    public func confirmImportPreview() {
        guard let importPreview else { return }
        guard let storageService else {
            importErrorMessage = "Could not import presets: \(PresetSidebarStorageError.storageUnavailable.localizedDescription)"
            return
        }
        do {
            let inserted = try importService.insert(importPreview, into: storageService)
            self.importPreview = nil
            selectedPresetID = inserted.first?.id
            reload()
            statusMessage = "Imported \(inserted.count) preset\(inserted.count == 1 ? "" : "s")."
        } catch let error as PresetImportError {
            importErrorMessage = error.description
        } catch {
            importErrorMessage = "Could not save imported presets: \(error.localizedDescription)"
        }
    }

    public func cancelImportPreview() {
        importPreview = nil
    }

    public func exportSelectedPreset(using dialogAdapter: PresetFileDialogAdapter = .live) {
        guard let selectedPresetID, let storedPreset = presets.first(where: { $0.id == selectedPresetID }) else {
            exportErrorMessage = "Select a preset before exporting."
            return
        }
        do {
            let data = try exportService.exportSinglePreset(storedPreset.preset)
            guard try writeExportData(data, defaultName: "\(storedPreset.displayName).json", using: dialogAdapter) else {
                statusMessage = nil
                return
            }
            statusMessage = "Exported \(storedPreset.displayName)."
        } catch {
            exportErrorMessage = "Could not export preset: \(error.localizedDescription)"
        }
    }

    public func exportAllPresets(using dialogAdapter: PresetFileDialogAdapter = .live) {
        guard !presets.isEmpty else {
            exportErrorMessage = "There are no local presets to export."
            return
        }
        do {
            let data = try exportService.exportMultiplePresets(presets.map(\.preset))
            guard try writeExportData(data, defaultName: "MightierAmp-Presets.json", using: dialogAdapter) else {
                statusMessage = nil
                return
            }
            statusMessage = "Exported \(presets.count) preset\(presets.count == 1 ? "" : "s")."
        } catch {
            exportErrorMessage = "Could not export presets: \(error.localizedDescription)"
        }
    }

    public func clearImportError() {
        importErrorMessage = nil
    }

    public func clearExportError() {
        exportErrorMessage = nil
    }

    public func clearStorageError() {
        storageErrorMessage = nil
    }

    private func writeExportData(_ data: Data, defaultName: String, using dialogAdapter: PresetFileDialogAdapter) throws -> Bool {
        switch dialogAdapter.savePresetFile(defaultName: defaultName) {
        case .cancelled:
            return false
        case .selected(let url):
            try data.write(to: url, options: [.atomic])
            return true
        }
    }
}

public enum PresetSidebarStorageError: LocalizedError, Equatable, Sendable {
    case storageUnavailable

    public var errorDescription: String? {
        switch self {
        case .storageUnavailable:
            "Local preset storage is unavailable."
        }
    }
}
