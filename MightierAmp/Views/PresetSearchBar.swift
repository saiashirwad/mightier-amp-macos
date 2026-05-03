import SwiftUI

struct PresetSearchBar: View {
    @Binding var text: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)

            TextField("Search presets", text: $text)
                .textFieldStyle(.plain)
                .accessibilityLabel("Search presets")

            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Label("Clear", systemImage: "xmark.circle.fill")
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .labelStyle(.iconOnly)
                .accessibilityLabel("Clear preset search")
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}
