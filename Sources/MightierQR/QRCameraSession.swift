@preconcurrency import AVFoundation
import Foundation

@MainActor
public final class QRCameraSession: NSObject, ObservableObject {
    public enum AuthorizationState: Equatable, Sendable {
        case notDetermined
        case authorized
        case denied
    }

    @Published public private(set) var authorizationState: AuthorizationState
    @Published public private(set) var lastError: QRValidationError?
    @Published public private(set) var decodedPreset: QRDecodedPreset?

    public let captureSession = AVCaptureSession()
    private let metadataOutput = AVCaptureMetadataOutput()
    private let decoder: QRDecoder
    private let sessionQueue = DispatchQueue(label: "app.mighty.MightierQR.camera-session")

    public init(decoder: QRDecoder = QRDecoder()) {
        self.decoder = decoder
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            self.authorizationState = .authorized
        case .denied, .restricted:
            self.authorizationState = .denied
        case .notDetermined:
            self.authorizationState = .notDetermined
        @unknown default:
            self.authorizationState = .denied
        }
        super.init()
    }

    public func requestPermissionAndConfigure() async {
        if authorizationState == .notDetermined {
            let granted = await AVCaptureDevice.requestAccess(for: .video)
            authorizationState = granted ? .authorized : .denied
        }
        guard authorizationState == .authorized else { return }
        configureSessionIfNeeded()
    }

    public func startRunning() {
        guard authorizationState == .authorized else { return }
        configureSessionIfNeeded()
        let captureSession = captureSession
        sessionQueue.async {
            guard !captureSession.isRunning else { return }
            captureSession.startRunning()
        }
    }

    public func stopRunning() {
        let captureSession = captureSession
        sessionQueue.async {
            guard captureSession.isRunning else { return }
            captureSession.stopRunning()
        }
    }

    private func configureSessionIfNeeded() {
        guard captureSession.inputs.isEmpty, captureSession.outputs.isEmpty else { return }
        captureSession.beginConfiguration()
        captureSession.sessionPreset = .high
        defer { captureSession.commitConfiguration() }

        guard let device = AVCaptureDevice.default(for: .video), let input = try? AVCaptureDeviceInput(device: device) else {
            authorizationState = .denied
            return
        }
        if captureSession.canAddInput(input) {
            captureSession.addInput(input)
        }
        if captureSession.canAddOutput(metadataOutput) {
            captureSession.addOutput(metadataOutput)
            metadataOutput.setMetadataObjectsDelegate(self, queue: .main)
            metadataOutput.metadataObjectTypes = [.qr]
        }
    }
}

extension QRCameraSession: AVCaptureMetadataOutputObjectsDelegate {
    public nonisolated func metadataOutput(
        _ output: AVCaptureMetadataOutput,
        didOutput metadataObjects: [AVMetadataObject],
        from connection: AVCaptureConnection
    ) {
        let payloads = metadataObjects.compactMap { ($0 as? AVMetadataMachineReadableCodeObject)?.stringValue }
        Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                guard !payloads.isEmpty else { return }
                guard payloads.count == 1 else {
                    throw QRValidationError.multipleQRCodesFound(payloads.count)
                }
                decodedPreset = try decoder.decode(payloads[0])
                lastError = nil
                stopRunning()
            } catch let error as QRValidationError {
                lastError = error
            } catch {
                lastError = .invalidPresetJSON(String(describing: error))
            }
        }
    }
}
