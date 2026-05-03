import SwiftUI
import MightierStorage

struct PresetListItemView: View {
    let preset: StoredPreset
    let isSelected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(preset.displayName)
                .font(.body.weight(isSelected ? .semibold : .regular))
                .lineLimit(1)

            HStack(spacing: 6) {
                if let category = preset.category, !category.isEmpty {
                    Text(category)
                } else {
                    Text("Uncategorized")
                }

                Text("•")

                Text(preset.updatedAt, format: .dateTime.month().day().hour().minute())
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Preset \(preset.displayName)")
        .accessibilityValue(preset.category ?? "Uncategorized")
    }
}
