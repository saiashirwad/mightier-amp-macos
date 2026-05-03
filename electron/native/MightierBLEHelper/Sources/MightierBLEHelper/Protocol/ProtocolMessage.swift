import Foundation

enum JSONValue: Codable, Equatable, Sendable {
    case string(String)
    case number(Double)
    case bool(Bool)
    case object([String: JSONValue])
    case array([JSONValue])
    case null

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Double.self) {
            self = .number(value)
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode([JSONValue].self) {
            self = .array(value)
        } else {
            self = .object(try container.decode([String: JSONValue].self))
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case let .string(value):
            try container.encode(value)
        case let .number(value):
            try container.encode(value)
        case let .bool(value):
            try container.encode(value)
        case let .object(value):
            try container.encode(value)
        case let .array(value):
            try container.encode(value)
        case .null:
            try container.encodeNil()
        }
    }
}

enum ProtocolMessageKind: String, Codable, Sendable {
    case handshake
    case request
    case response
    case event
}

struct ProtocolMetadata: Codable, Equatable, Sendable {
    let timeoutMs: Int?
    let cancellationId: String?
}

struct DeviceReference: Codable, Equatable, Sendable {
    let id: String
    let name: String
}

struct HelperCapabilities: Codable, Equatable, Sendable {
    struct CrashRestart: Codable, Equatable, Sendable {
        let maxAttempts: Int
        let backoffMs: Int
        let emitsHealthEvents: Bool
    }

    struct MIDI: Codable, Equatable, Sendable {
        let rawRendererWritesAllowed: Bool
        let serviceUUID: String
        let characteristicUUID: String
    }

    let commands: [CommandType]
    let events: [EventType]
    let cancellation: Bool
    let timeouts: Bool
    let stdoutProtocolOnly: Bool
    let diagnosticsStream: String
    let crashRestart: CrashRestart
    let midi: MIDI
}

struct HandshakeMessage: Codable, Equatable, Sendable {
    enum Role: String, Codable, Sendable {
        case client
        case helper
    }

    let protocolVersion: ProtocolVersion
    let kind: ProtocolMessageKind
    let timestamp: Date
    let role: Role
    let id: String
    let supportedProtocolVersions: [ProtocolVersion]
    let selectedProtocolVersion: ProtocolVersion?
    let capabilities: HelperCapabilities?
}

enum ProtocolMessage: Equatable, Sendable {
    case handshake(HandshakeMessage)
    case request(AnyCommandRequest)
    case response(ResponseMessage)
    case event(AnyEventMessage)
}

extension ProtocolMessage: Codable {
    private enum CodingKeys: String, CodingKey {
        case protocolVersion
        case kind
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let version = try container.decode(String.self, forKey: .protocolVersion)
        guard version == ProtocolVersion.v1.rawValue else {
            throw ProtocolDecodeError.versionMismatch(version)
        }

        let kind = try container.decode(ProtocolMessageKind.self, forKey: .kind)
        switch kind {
        case .handshake:
            self = .handshake(try HandshakeMessage(from: decoder))
        case .request:
            self = .request(try AnyCommandRequest(from: decoder))
        case .response:
            self = .response(try ResponseMessage(from: decoder))
        case .event:
            self = .event(try AnyEventMessage(from: decoder))
        }
    }

    func encode(to encoder: Encoder) throws {
        switch self {
        case let .handshake(message):
            try message.encode(to: encoder)
        case let .request(message):
            try message.encode(to: encoder)
        case let .response(message):
            try message.encode(to: encoder)
        case let .event(message):
            try message.encode(to: encoder)
        }
    }
}

enum JSONLinesProtocolCodec {
    static let newline = "\n"

    static func decodeLine(_ line: String, decoder: JSONDecoder = configuredDecoder()) throws -> ProtocolMessage {
        guard line.hasSuffix(newline) else {
            throw ProtocolDecodeError.malformedLine("Protocol lines must end with LF.")
        }

        let body = String(line.dropLast())
        guard !body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw ProtocolDecodeError.malformedLine("Protocol lines must contain one JSON object.")
        }

        guard let data = body.data(using: .utf8) else {
            throw ProtocolDecodeError.malformedLine("Protocol line must be UTF-8.")
        }

        return try decoder.decode(ProtocolMessage.self, from: data)
    }

    static func encodeLine(_ message: ProtocolMessage, encoder: JSONEncoder = configuredEncoder()) throws -> String {
        let data = try encoder.encode(message)
        guard let json = String(data: data, encoding: .utf8) else {
            throw ProtocolDecodeError.malformedLine("Encoded protocol message was not UTF-8.")
        }
        return json + newline
    }

    static func configuredDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    static func configuredEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }
}
