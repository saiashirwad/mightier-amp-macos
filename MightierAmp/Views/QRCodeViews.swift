import AppKit
import AVFoundation
import MightierCore
import MightierQR
import SwiftUI
import UniformTypeIdentifiers

struct QRShareSheet: View {
    let preset: Preset
    @Environment(\.dismiss) private var dismiss
    @State private var qrImage: CGImage?
    @State private var errorMessage: String?

    var body: some View {
        VStack(spacing: 18) {
            Text("Share Preset QR")
                .font(.title2.bold())

            if let qrImage {
                Image(decorative: qrImage, scale: 1)
                    .interpolation(.none)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 280, height: 280)
                    .accessibilityLabel("Generated preset QR code")
                    .accessibilityIdentifier("GeneratedQRCodeImage")
            } else if let errorMessage {
                Text(errorMessage)
                    .foregroundStyle(.red)
                    .accessibilityIdentifier("QRCodeGenerationError")
            } else {
                ProgressView()
            }

            HStack {
                Spacer()
                Button("Close") { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }
        }
        .padding(24)
        .frame(minWidth: 360, minHeight: 400)
        .task {
            do {
                let generator = QRGenerator()
                qrImage = try generator.makeCGImage(for: generator.qrString(for: preset), minimumSize: 280)
            } catch {
                errorMessage = "Could not generate QR: \(error.localizedDescription)"
            }
        }
    }
}

struct QRScanSheet: View {
    let onImport: (QRDecodedPreset) -> Void
    let onCancel: () -> Void

    @StateObject private var cameraSession = QRCameraSession()
    @State private var importErrorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Scan Preset QR")
                .font(.title2.bold())

            content

            if let message = cameraSession.lastError?.description ?? importErrorMessage {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .accessibilityIdentifier("QRScanErrorMessage")
            }

            HStack {
                Button("Import QR Image", action: importImage)
                    .accessibilityIdentifier("ImportQRImageFallbackButton")

                Spacer()

                Button("Cancel", role: .cancel, action: onCancel)
                    .keyboardShortcut(.cancelAction)
            }
        }
        .padding(24)
        .frame(minWidth: 460, minHeight: 420)
        .task {
            await cameraSession.requestPermissionAndConfigure()
            cameraSession.startRunning()
        }
        .onDisappear { cameraSession.stopRunning() }
        .onChange(of: cameraSession.decodedPreset) { decodedPreset in
            if let decodedPreset {
                onImport(decodedPreset)
            }
        }
        .accessibilityIdentifier("QRScanSheet")
    }

    @ViewBuilder private var content: some View {
        switch cameraSession.authorizationState {
        case .authorized:
            CameraPreviewView(session: cameraSession.captureSession)
                .frame(minHeight: 260)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(.secondary.opacity(0.4), lineWidth: 1)
                )
                .accessibilityIdentifier("QRCameraPreview")
        case .notDetermined:
            ProgressView("Requesting camera permission...")
                .frame(maxWidth: .infinity, minHeight: 260)
        case .denied:
            VStack(spacing: 10) {
                Image(systemName: "camera.fill")
                    .font(.largeTitle)
                    .foregroundStyle(.secondary)
                Text("Camera access is unavailable.")
                    .font(.headline)
                Text("Import a QR image file instead; camera access is optional.")
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, minHeight: 260)
            .accessibilityIdentifier("QRCameraDeniedFallback")
        }
    }

    private func importImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png, .jpeg, .tiff, .gif, .bmp]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false

        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let decodedPreset = try QRImageImporter().importPreset(from: url)
            importErrorMessage = nil
            onImport(decodedPreset)
        } catch {
            importErrorMessage = error.localizedDescription
        }
    }
}

private struct CameraPreviewView: NSViewRepresentable {
    let session: AVCaptureSession

    func makeNSView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.videoPreviewLayer.session = session
        view.videoPreviewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateNSView(_ nsView: PreviewView, context: Context) {
        nsView.videoPreviewLayer.session = session
    }
}

private final class PreviewView: NSView {
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        wantsLayer = true
    }

    override var wantsUpdateLayer: Bool { true }

    var videoPreviewLayer: AVCaptureVideoPreviewLayer {
        guard let previewLayer = layer as? AVCaptureVideoPreviewLayer else {
            let previewLayer = AVCaptureVideoPreviewLayer()
            layer = previewLayer
            return previewLayer
        }
        return previewLayer
    }

    override func makeBackingLayer() -> CALayer {
        AVCaptureVideoPreviewLayer()
    }
}
