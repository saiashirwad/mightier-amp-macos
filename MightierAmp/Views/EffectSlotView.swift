import SwiftUI
import MightierCore

struct EffectSlotView: View {
    @ObservedObject var viewModel: EffectSlotViewModel
    let isSelected: Bool
    let onSelect: () -> Void
    
    var body: some View {
        Button(action: onSelect) {
            VStack {
                HStack {
                    Text(viewModel.slot.name)
                        .font(.caption)
                        .fontWeight(.bold)
                    Spacer()
                    Toggle("", isOn: $viewModel.isEnabled)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                }
                
                Spacer()
                
                if viewModel.slot.isSwitchable {
                    Menu {
                        ForEach(viewModel.availableDefinitions) { def in
                            Button(def.name) {
                                do {
                                    try viewModel.switchType(to: def)
                                } catch {}
                            }
                        }
                    } label: {
                        Text(viewModel.currentDefinition.name)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                    .menuStyle(.borderlessButton)
                    .font(.caption)
                } else {
                    Text(viewModel.currentDefinition.name)
                        .font(.caption)
                        .lineLimit(1)
                }
            }
            .padding(8)
            .frame(width: 120, height: 80)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(isSelected ? Color.accentColor.opacity(0.2) : Color(NSColor.controlBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(isSelected ? Color.accentColor : Color(NSColor.separatorColor), lineWidth: isSelected ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
        .opacity(viewModel.isEnabled ? 1.0 : 0.5)
        .accessibilityIdentifier("EffectSlot_\(viewModel.slot.name)")

    }
}
