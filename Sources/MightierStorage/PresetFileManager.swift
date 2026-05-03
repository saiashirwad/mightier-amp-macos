import Foundation

public struct PresetFileManager {
    public let applicationSupportRoot: URL
    public let fileManager: FileManager

    public init(applicationSupportRoot: URL? = nil, fileManager: FileManager = .default) throws {
        self.fileManager = fileManager
        if let applicationSupportRoot {
            self.applicationSupportRoot = applicationSupportRoot
        } else {
            self.applicationSupportRoot = try fileManager.url(
                for: .applicationSupportDirectory,
                in: .userDomainMask,
                appropriateFor: nil,
                create: true
            )
        }
    }

    public var presetsDirectory: URL {
        applicationSupportRoot
            .appendingPathComponent("MightierAmp", isDirectory: true)
            .appendingPathComponent("presets", isDirectory: true)
    }

    public func ensurePresetsDirectoryExists() throws {
        try fileManager.createDirectory(at: presetsDirectory, withIntermediateDirectories: true)
    }

    public func presetFileURL(for id: UUID) -> URL {
        presetsDirectory.appendingPathComponent(id.uuidString).appendingPathExtension("json")
    }

    public func presetFileURLs() throws -> [URL] {
        guard fileManager.fileExists(atPath: presetsDirectory.path) else { return [] }

        return try fileManager.contentsOfDirectory(
            at: presetsDirectory,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        )
        .filter { $0.pathExtension == "json" }
        .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    public func readPresetData(at url: URL) throws -> Data {
        try Data(contentsOf: url)
    }

    public func writePresetData(_ data: Data, for id: UUID) throws {
        try ensurePresetsDirectoryExists()

        let destinationURL = presetFileURL(for: id)
        let temporaryURL = presetsDirectory
            .appendingPathComponent(".")
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("tmp")

        try data.write(to: temporaryURL, options: [.atomic])

        if fileManager.fileExists(atPath: destinationURL.path) {
            _ = try fileManager.replaceItemAt(destinationURL, withItemAt: temporaryURL)
        } else {
            try fileManager.moveItem(at: temporaryURL, to: destinationURL)
        }
    }

    public func deletePresetFile(for id: UUID) throws {
        let url = presetFileURL(for: id)
        guard fileManager.fileExists(atPath: url.path) else { return }
        try fileManager.removeItem(at: url)
    }
}
