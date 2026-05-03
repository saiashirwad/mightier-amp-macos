import Foundation

protocol ProtocolTransport: AnyObject {
    func send(_ message: ProtocolMessage) throws
    func log(_ message: String)
}

final class StdioTransport: ProtocolTransport {
    private let output = FileHandle.standardOutput
    private let diagnostics = FileHandle.standardError
    private let lock = NSLock()

    func send(_ message: ProtocolMessage) throws {
        let line = try JSONLinesProtocolCodec.encodeLine(message)
        guard let data = line.data(using: .utf8) else { return }
        lock.lock()
        defer { lock.unlock() }
        output.write(data)
    }

    func log(_ message: String) {
        let line = "[MightierBLEHelper] \(message)\n"
        guard let data = line.data(using: .utf8) else { return }
        diagnostics.write(data)
    }
}

final class RecordingTransport: ProtocolTransport {
    private(set) var messages: [ProtocolMessage] = []
    private(set) var diagnostics: [String] = []

    func send(_ message: ProtocolMessage) throws {
        messages.append(message)
    }

    func log(_ message: String) {
        diagnostics.append(message)
    }
}

enum ProtocolMessageFactory {
    static func response(for request: AnyCommandRequest, ok: Bool, payload: [String: JSONValue]? = nil, error: ProtocolErrorEnvelope? = nil) -> ProtocolMessage {
        .response(ResponseMessage(
            protocolVersion: .v1,
            kind: .response,
            timestamp: Date(),
            id: request.id,
            ok: ok,
            command: request.command,
            payload: payload,
            error: error
        ))
    }

    static func event(_ event: EventType, id: String? = nil, payload: EventPayload) -> ProtocolMessage {
        .event(AnyEventMessage(protocolVersion: .v1, kind: .event, timestamp: Date(), event: event, id: id, payload: payload))
    }

    static func helperHandshake() -> ProtocolMessage {
        .handshake(HandshakeMessage(
            protocolVersion: .v1,
            kind: .handshake,
            timestamp: Date(),
            role: .helper,
            id: UUID().uuidString,
            supportedProtocolVersions: [.v1],
            selectedProtocolVersion: .v1,
            capabilities: HelperCapabilities(
                commands: [.scanStart, .scanStop, .connect, .disconnect, .parameterCommit, .channelSelect, .presetRead, .presetWrite, .requestCancel, .helperShutdown],
                events: [.scanResult, .connectionState, .midiInbound, .deviceProfile, .helperHealth],
                cancellation: true,
                timeouts: true,
                stdoutProtocolOnly: true,
                diagnosticsStream: "stderr",
                crashRestart: .init(maxAttempts: 3, backoffMs: 500, emitsHealthEvents: true),
                midi: .init(
                    rawRendererWritesAllowed: false,
                    serviceUUID: MightierBLEConstants.midiServiceUUID,
                    characteristicUUID: MightierBLEConstants.midiCharacteristicUUID
                )
            )
        ))
    }
}
