import Foundation
import MightierCore

public struct PresetSearchFilter: Sendable {
    public var query: String

    public init(query: String = "") {
        self.query = query
    }

    public func matches(_ preset: StoredPreset) -> Bool {
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedQuery.isEmpty else { return true }

        return preset.displayName.range(of: trimmedQuery, options: [.caseInsensitive, .diacriticInsensitive]) != nil
    }

    public func apply(to presets: [StoredPreset]) -> [StoredPreset] {
        presets.filter { matches($0) }
    }
}

public struct StoredPreset: Identifiable, Equatable, Sendable {
    public let id: UUID
    public var preset: Preset
    public var displayName: String
    public var category: String?
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID,
        preset: Preset,
        displayName: String,
        category: String? = nil,
        createdAt: Date,
        updatedAt: Date
    ) {
        self.id = id
        self.preset = preset
        self.displayName = displayName
        self.category = category
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
