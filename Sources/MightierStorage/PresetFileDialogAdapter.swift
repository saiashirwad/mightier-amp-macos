import AppKit
import Foundation
import UniformTypeIdentifiers

public enum PresetFileDialogResult: Equatable, Sendable {
    case selected(URL)
    case cancelled
}

public struct PresetFileDialogAdapter {
    private let openPresetFileHandler: @MainActor () -> PresetFileDialogResult
    private let savePresetFileHandler: @MainActor (_ defaultName: String) -> PresetFileDialogResult

    public init(
        openPresetFile: @escaping @MainActor () -> PresetFileDialogResult,
        savePresetFile: @escaping @MainActor (_ defaultName: String) -> PresetFileDialogResult
    ) {
        self.openPresetFileHandler = openPresetFile
        self.savePresetFileHandler = savePresetFile
    }

    public static var live: PresetFileDialogAdapter {
        PresetFileDialogAdapter(
            openPresetFile: {
                let panel = NSOpenPanel()
                panel.allowedContentTypes = [.json]
                panel.allowsMultipleSelection = false
                panel.canChooseDirectories = false
                panel.canChooseFiles = true
                panel.message = "Choose a Mightier Amp preset JSON file to preview before importing."
                panel.prompt = "Preview Import"
                guard panel.runModal() == .OK, let url = panel.url else { return .cancelled }
                return .selected(url)
            },
            savePresetFile: { defaultName in
                let panel = NSSavePanel()
                panel.allowedContentTypes = [.json]
                panel.nameFieldStringValue = defaultName
                panel.message = "Choose where to export the preset JSON file."
                panel.prompt = "Export"
                guard panel.runModal() == .OK, let url = panel.url else { return .cancelled }
                return .selected(url)
            }
        )
    }

    @MainActor public func openPresetFile() -> PresetFileDialogResult {
        openPresetFileHandler()
    }

    @MainActor public func savePresetFile(defaultName: String) -> PresetFileDialogResult {
        savePresetFileHandler(defaultName)
    }
}
