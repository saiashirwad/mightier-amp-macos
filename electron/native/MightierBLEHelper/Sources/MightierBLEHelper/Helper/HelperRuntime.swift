import Foundation

final class HelperRuntime {
    private let manager: BLEManager
    private let transport: ProtocolTransport
    private(set) var isShuttingDown = false

    init(manager: BLEManager, transport: ProtocolTransport) {
        self.manager = manager
        self.transport = transport
        bindManagerEvents()
    }

    func start() {
        send(ProtocolMessageFactory.helperHandshake())
        send(ProtocolMessageFactory.event(
            .helperHealth,
            payload: .helperHealth(HelperHealthPayload(status: .ready, message: "BLE helper ready.", pid: Int(ProcessInfo.processInfo.processIdentifier), restartAttempt: nil, error: nil))
        ))
    }

    func handleLine(_ line: String) {
        do {
            let message = try JSONLinesProtocolCodec.decodeLine(line)
            guard case let .request(request) = message else { return }
            handle(request)
        } catch let error as ProtocolDecodeError {
            transport.log("Protocol decode error: \(error)")
        } catch {
            transport.log("Unexpected protocol error: \(error.localizedDescription)")
        }
    }

    func handle(_ request: AnyCommandRequest) {
        if isShuttingDown, request.command != .helperShutdown {
            let error = ProtocolErrorEnvelope(code: .helperShuttingDown, message: "Helper is shutting down.", retryable: false, details: nil)
            send(ProtocolMessageFactory.response(for: request, ok: false, error: error))
            return
        }

        switch request.payload {
        case let .scanStart(payload):
            manager.startScan(
                timeout: TimeInterval(payload.scanTimeoutMs ?? 5_000) / 1_000,
                allowDuplicates: payload.allowDuplicates ?? true
            )
            send(ProtocolMessageFactory.response(for: request, ok: true))
        case .scanStop:
            manager.stopScan()
            send(ProtocolMessageFactory.response(for: request, ok: true))
        case let .connect(payload):
            guard let id = UUID(uuidString: payload.deviceId) else {
                let error = ProtocolErrorEnvelope(code: .bleDeviceNotFound, message: "Invalid device UUID.", retryable: false, details: nil)
                send(ProtocolMessageFactory.response(for: request, ok: false, error: error))
                return
            }
            manager.connect(to: id, timeout: TimeInterval(payload.connectionTimeoutMs ?? 10_000) / 1_000)
            send(ProtocolMessageFactory.response(for: request, ok: true))
        case let .disconnect(payload):
            manager.disconnect(reason: payload.reason ?? "Disconnected. Ready to reconnect.")
            send(ProtocolMessageFactory.response(for: request, ok: true))
        case let .parameterCommit(payload):
            let ok = manager.send(parameter: payload)
            send(ProtocolMessageFactory.response(for: request, ok: ok, error: ok ? nil : manager.lastError?.protocolError))
        case let .channelSelect(payload):
            let ok = manager.select(channel: payload.channel)
            send(ProtocolMessageFactory.response(for: request, ok: ok, error: ok ? nil : manager.lastError?.protocolError))
        case .presetRead, .presetWrite:
            let error = ProtocolErrorEnvelope(code: .bleWriteFailed, message: "Preset read/write is not implemented in the helper core yet.", retryable: false, details: nil)
            send(ProtocolMessageFactory.response(for: request, ok: false, error: error))
        case .requestCancel:
            send(ProtocolMessageFactory.response(for: request, ok: true))
        case let .helperShutdown(payload):
            isShuttingDown = true
            manager.shutdown()
            send(ProtocolMessageFactory.response(for: request, ok: true))
            send(ProtocolMessageFactory.event(
                .helperHealth,
                payload: .helperHealth(HelperHealthPayload(status: .shuttingDown, message: payload.reason ?? "Helper shutting down.", pid: Int(ProcessInfo.processInfo.processIdentifier), restartAttempt: nil, error: nil))
            ))
        }
    }

    private func bindManagerEvents() {
        manager.onStateChange = { [weak self] state in
            self?.send(ProtocolMessageFactory.event(
                .connectionState,
                payload: .connectionState(ConnectionStatePayload(state: state.protocolState, message: state.message, device: state.deviceReference))
            ))
        }
        manager.onScanResult = { [weak self] result in
            self?.send(ProtocolMessageFactory.event(
                .scanResult,
                payload: .scanResult(ScanResultPayload(
                    id: result.id.uuidString,
                    name: result.name,
                    rssi: result.rssi,
                    serviceUUIDs: [MightierBLEConstants.midiServiceUUID],
                    isConnectable: true
                ))
            ))
        }
        manager.onMIDIInbound = { [weak self] deviceId, bytes in
            self?.send(ProtocolMessageFactory.event(
                .midiInbound,
                payload: .midiInbound(MIDIInboundPayload(deviceId: deviceId.uuidString, bytes: bytes, receivedAt: Date()))
            ))
        }
        manager.onDeviceProfile = { [weak self] deviceId, profile in
            self?.send(ProtocolMessageFactory.event(
                .deviceProfile,
                payload: .deviceProfile(profile.protocolPayload(deviceId: deviceId))
            ))
        }
        manager.onError = { [weak self] error in
            self?.send(ProtocolMessageFactory.event(
                .helperHealth,
                payload: .helperHealth(HelperHealthPayload(status: .degraded, message: error.message, pid: Int(ProcessInfo.processInfo.processIdentifier), restartAttempt: nil, error: error.protocolError))
            ))
        }
    }

    private func send(_ message: ProtocolMessage) {
        do {
            try transport.send(message)
        } catch {
            transport.log("Failed to encode protocol message: \(error.localizedDescription)")
        }
    }
}
