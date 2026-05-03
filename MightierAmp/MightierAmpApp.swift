import SwiftUI
import AppKit
import MightierBLE

@main
struct MightierAmpApp: App {
    @StateObject private var appModel = AppModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(appModel)
        }
        .commands {
            MightierCommands(appModel: appModel)
        }
        
        MenuBarExtra("Mightier Amp", systemImage: "guitars") {
            let statusText = {
                switch appModel.bleState {
                case .connected: return "Status: Connected"
                case .scanning: return "Status: Scanning..."
                default: return "Status: Disconnected"
                }
            }()
            
            Text(statusText)
            
            Divider()
            
            Button {
                if case .connected = appModel.bleState {
                    appModel.disconnect()
                } else {
                    appModel.startScan()
                    if let first = appModel.scanResults.first {
                        appModel.connect(to: first.id)
                    }
                }
            } label: {
                Text(appModel.bleState == .connected ? "Disconnect" : "Connect")
            }
            .keyboardShortcut("C", modifiers: [.command])
            
            Divider()
            
            Button("Show Main Window") {
                if let window = NSApp.windows.first {
                    window.makeKeyAndOrderFront(nil)
                    NSApp.activate(ignoringOtherApps: true)
                }
            }
            
            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q", modifiers: [.command])
        }
    }
}

struct MightierCommands: Commands {
    @ObservedObject var appModel: AppModel
    
    var body: some Commands {
        CommandMenu("Amp") {
            Button("Scan") {
                appModel.startScan()
            }
            .keyboardShortcut("r", modifiers: [.command])
            
            Button("Connect / Disconnect") {
                if case .connected = appModel.bleState {
                    appModel.disconnect()
                } else {
                    appModel.startScan()
                    if let first = appModel.scanResults.first {
                        appModel.connect(to: first.id)
                    }
                }
            }
            .keyboardShortcut("C", modifiers: [.command, .shift])
        }
        
        CommandGroup(replacing: .newItem) {
            Button("Import Preset") {
                NotificationCenter.default.post(name: NSNotification.Name("ImportPreset"), object: nil)
            }
            .keyboardShortcut("i", modifiers: [.command])
            
            Button("Export Preset") {
                
            }
            .keyboardShortcut("e", modifiers: [.command])
            
            Button("Save Preset to Device") {
                appModel.saveCurrentPresetLocally()
            }
            .keyboardShortcut("s", modifiers: [.command])
        }
        
        CommandGroup(after: .newItem) {
            Button("Show QR Code") {
                NotificationCenter.default.post(name: NSNotification.Name("ShowQRShare"), object: nil)
            }
            .keyboardShortcut("Q", modifiers: [.command, .shift])
        }
    }
}
