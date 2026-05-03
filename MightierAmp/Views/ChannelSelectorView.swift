import SwiftUI

struct ChannelSelectorView: View {
    let channels = ["A", "B", "C", "D"]
    @State private var selectedChannel = "A"
    let onSave: () -> Void
    
    var body: some View {
        HStack {
            Picker("Channel", selection: $selectedChannel) {
                ForEach(channels, id: \.self) { channel in
                    Text("Channel \(channel)").tag(channel)
                }
            }
            .pickerStyle(.segmented)
            .frame(width: 250)
            .accessibilityIdentifier("ChannelSelector")
            
            Spacer()
            
            Button("Save") {
                onSave()
            }
            .accessibilityIdentifier("SaveChannelButton")
        }
        .padding()
    }
}
