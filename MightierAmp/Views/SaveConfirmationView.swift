import SwiftUI

struct SaveConfirmationView: View {
    let channelName: String
    let onConfirm: () -> Void
    let onCancel: () -> Void
    
    var body: some View {
        VStack(spacing: 20) {
            Text("Overwrite Channel \(channelName)?")
                .font(.headline)
            
            Text("This will overwrite the preset saved in this channel.")
                .multilineTextAlignment(.center)
            
            HStack(spacing: 16) {
                Button("Cancel", role: .cancel) {
                    onCancel()
                }
                .keyboardShortcut(.escape, modifiers: [])
                .accessibilityIdentifier("CancelSaveButton")
                
                Button("Overwrite") {
                    onConfirm()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .accessibilityIdentifier("ConfirmSaveButton")
            }
        }
        .padding(24)
        .frame(width: 300)
        .accessibilityIdentifier("SaveConfirmationSheet")
    }
}
