import Foundation

enum CommandType: String, Codable, Sendable {
    case scanStart = "scan.start"
    case scanStop = "scan.stop"
    case connect
    case disconnect
    case parameterCommit = "parameter.commit"
    case channelSelect = "channel.select"
    case presetRead = "preset.read"
    case presetWrite = "preset.write"
    case requestCancel = "request.cancel"
    case helperShutdown = "helper.shutdown"
}

enum ChannelID: String, Codable, Sendable {
    case a = "A"
    case b = "B"
    case c = "C"
    case d = "D"
}

struct PresetDocument: Codable, Equatable, Sendable {
    struct Slot: Codable, Equatable, Sendable {
        let slot: Int
        let effectId: Int?
        let enabled: Bool?
        let parameters: [String: Double]
    }

    let schemaVersion: Int
    let name: String?
    let channel: ChannelID?
    let slots: [Slot]
}

struct ScanStartPayload: Codable, Equatable, Sendable {
    let allowDuplicates: Bool?
    let scanTimeoutMs: Int?
}

struct EmptyPayload: Codable, Equatable, Sendable {}

struct ConnectPayload: Codable, Equatable, Sendable {
    let deviceId: String
    let connectionTimeoutMs: Int?
}

struct DisconnectPayload: Codable, Equatable, Sendable {
    let reason: String?
}

struct ParameterCommitPayload: Codable, Equatable, Sendable {
    let slot: Int
    let parameter: String
    let value: Double
}

struct ChannelSelectPayload: Codable, Equatable, Sendable {
    let channel: ChannelID
}

struct PresetReadPayload: Codable, Equatable, Sendable {
    let channel: ChannelID?
}

struct PresetWritePayload: Codable, Equatable, Sendable {
    let preset: PresetDocument
    let targetChannel: ChannelID?
}

struct RequestCancelPayload: Codable, Equatable, Sendable {
    let targetRequestId: String
    let reason: String?
}

struct HelperShutdownPayload: Codable, Equatable, Sendable {
    let reason: String?
    let gracePeriodMs: Int?
}

enum CommandPayload: Equatable, Sendable {
    case scanStart(ScanStartPayload)
    case scanStop(EmptyPayload)
    case connect(ConnectPayload)
    case disconnect(DisconnectPayload)
    case parameterCommit(ParameterCommitPayload)
    case channelSelect(ChannelSelectPayload)
    case presetRead(PresetReadPayload)
    case presetWrite(PresetWritePayload)
    case requestCancel(RequestCancelPayload)
    case helperShutdown(HelperShutdownPayload)
}

struct AnyCommandRequest: Equatable, Sendable {
    let protocolVersion: ProtocolVersion
    let kind: ProtocolMessageKind
    let timestamp: Date
    let id: String
    let command: CommandType
    let metadata: ProtocolMetadata?
    let payload: CommandPayload
}

extension AnyCommandRequest: Codable {
    private enum CodingKeys: String, CodingKey {
        case protocolVersion
        case kind
        case timestamp
        case id
        case command
        case metadata
        case payload
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        protocolVersion = try container.decode(ProtocolVersion.self, forKey: .protocolVersion)
        kind = try container.decode(ProtocolMessageKind.self, forKey: .kind)
        timestamp = try container.decode(Date.self, forKey: .timestamp)
        id = try container.decode(String.self, forKey: .id)
        command = try container.decode(CommandType.self, forKey: .command)
        metadata = try container.decodeIfPresent(ProtocolMetadata.self, forKey: .metadata)

        switch command {
        case .scanStart:
            payload = .scanStart(try container.decode(ScanStartPayload.self, forKey: .payload))
        case .scanStop:
            payload = .scanStop(try container.decode(EmptyPayload.self, forKey: .payload))
        case .connect:
            payload = .connect(try container.decode(ConnectPayload.self, forKey: .payload))
        case .disconnect:
            payload = .disconnect(try container.decode(DisconnectPayload.self, forKey: .payload))
        case .parameterCommit:
            payload = .parameterCommit(try container.decode(ParameterCommitPayload.self, forKey: .payload))
        case .channelSelect:
            payload = .channelSelect(try container.decode(ChannelSelectPayload.self, forKey: .payload))
        case .presetRead:
            payload = .presetRead(try container.decode(PresetReadPayload.self, forKey: .payload))
        case .presetWrite:
            payload = .presetWrite(try container.decode(PresetWritePayload.self, forKey: .payload))
        case .requestCancel:
            payload = .requestCancel(try container.decode(RequestCancelPayload.self, forKey: .payload))
        case .helperShutdown:
            payload = .helperShutdown(try container.decode(HelperShutdownPayload.self, forKey: .payload))
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(protocolVersion, forKey: .protocolVersion)
        try container.encode(kind, forKey: .kind)
        try container.encode(timestamp, forKey: .timestamp)
        try container.encode(id, forKey: .id)
        try container.encode(command, forKey: .command)
        try container.encodeIfPresent(metadata, forKey: .metadata)

        switch payload {
        case let .scanStart(value):
            try container.encode(value, forKey: .payload)
        case let .scanStop(value):
            try container.encode(value, forKey: .payload)
        case let .connect(value):
            try container.encode(value, forKey: .payload)
        case let .disconnect(value):
            try container.encode(value, forKey: .payload)
        case let .parameterCommit(value):
            try container.encode(value, forKey: .payload)
        case let .channelSelect(value):
            try container.encode(value, forKey: .payload)
        case let .presetRead(value):
            try container.encode(value, forKey: .payload)
        case let .presetWrite(value):
            try container.encode(value, forKey: .payload)
        case let .requestCancel(value):
            try container.encode(value, forKey: .payload)
        case let .helperShutdown(value):
            try container.encode(value, forKey: .payload)
        }
    }
}

struct ResponseMessage: Codable, Equatable, Sendable {
    let protocolVersion: ProtocolVersion
    let kind: ProtocolMessageKind
    let timestamp: Date
    let id: String
    let ok: Bool
    let command: CommandType
    let payload: [String: JSONValue]?
    let error: ProtocolErrorEnvelope?
}
