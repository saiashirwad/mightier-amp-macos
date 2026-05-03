import SwiftUI
import MightierCore

struct EffectsChainView: View {
    @ObservedObject var viewModel: EffectsChainViewModel
    
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(viewModel.slots) { slotVM in
                    EffectSlotView(
                        viewModel: slotVM,
                        isSelected: viewModel.selectedSlot?.id == slotVM.id
                    ) {
                        viewModel.selectedSlot = slotVM
                    }
                }
            }
            .padding()
        }
        .background(Color(NSColor.windowBackgroundColor))
        .accessibilityIdentifier("EffectsChain")
    }
}
