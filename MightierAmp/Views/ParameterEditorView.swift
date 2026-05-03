import SwiftUI
import MightierCore

struct ParameterEditorView: View {
    @ObservedObject var viewModel: EffectSlotViewModel
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Parameters")
                .font(.headline)
            
            if viewModel.parameters.isEmpty {
                Text("No parameters available")
                    .foregroundStyle(.secondary)
                    .italic()
            } else {
                ForEach(viewModel.parameters) { paramVM in
                    ParameterSlider(viewModel: paramVM)
                }
            }
            Spacer()
        }
        .padding()
    }
}

struct ParameterSlider: View {
    @ObservedObject var viewModel: ParameterControlViewModel
    
    var body: some View {
        VStack(alignment: .leading) {
            HStack {
                Text(viewModel.parameter.name)
                Spacer()
                Text(String(format: "%.1f", viewModel.value))
                    .foregroundStyle(.secondary)
            }
            
            Slider(
                value: $viewModel.value,
                in: viewModel.parameter.range,
                onEditingChanged: { editing in
                    if !editing {
                        viewModel.dragEnded()
                    }
                }
            )
            .accessibilityIdentifier("ParameterSlider_\(viewModel.parameter.name)")
        }
    }
}
