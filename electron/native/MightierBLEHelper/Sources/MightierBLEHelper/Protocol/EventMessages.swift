import Foundation

enum EventType: String, Codable, Sendable {
    case scanResult = "scan.result"
    case connectionState = "connection.state"
    case midiInbound = "midi.inbound"
    case deviceProfile = "device.profile"
    case helperHealth = "helper.health"
}

enum ConnectionState: String, Codable, Sendable {
    case poweredOn
    case poweredOff
    case unauthorized
    case unsupported
    case resetting
    case scanning
    case connecting
    case discovering
    case connected
    case disconnected
}

enum HelperHealthStatus: String, Codable, Sendable {
    case ready
    case degraded
    case crashed
    case restarting
    case restartExhausted
    case shuttingDown
}

struct ScanResultPayload: Codable, Equatable, Sendable {
    let id: String
    let name: String
    let rssi: Int
    let serviceUUIDs: [String]
    let isConnectable: Bool?
}

struct ConnectionStatePayload: Codable, Equatable, Sendable {
    let state: ConnectionState
    let message: String
    let device: DeviceReference?
}

struct MIDIInboundPayload: Codable, Equatable, Sendable {
    let deviceId: String
    let bytes: [UInt8]
    let receivedAt: Date
}

struct DeviceProfilePayload: Codable, Equatable, Sendable {
    let deviceId: String
    let productName: String
    let productStringId: String
    let vendorId: Int
    let productVid: Int
    let firmwareByte: Int?
    let channels: Int
    let effectsChainLength: Int
    let midiServiceUUID: String
    let midiCharacteristicUUID: String
}

struct HelperHealthPayload: Codable, Equatable, Sendable {
    let status: HelperHealthStatus
    let message: String
    let pid: Int?
    let restartAttempt: Int?
    let error: ProtocolErrorEnvelope?
}

enum EventPayload: Equatable, Sendable {
    case scanResult(ScanResultPayload)
    case connectionState(ConnectionStatePayload)
    case midiInbound(MIDIInboundPayload)
    case deviceProfile(DeviceProfilePayload)
    case helperHealth(HelperHealthPayload)
}

struct AnyEventMessage: Equatable, Sendable {
    let protocolVersion: ProtocolVersion
    let kind: ProtocolMessageKind
    let timestamp: Date
    let event: EventType
    let id: String?
    let payload: EventPayload
}

extension AnyEventMessage: Codable {
    private enum CodingKeys: String, CodingKey {
        case protocolVersion
        case kind
        case timestamp
        case event
        case id
        case payload
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        protocolVersion = try container.decode(ProtocolVersion.self, forKey: .protocolVersion)
        kind = try container.decode(ProtocolMessageKind.self, forKey: .kind)
        timestamp = try container.decode(Date.self, forKey: .timestamp)
        event = try container.decode(EventType.self, forKey: .event)
        id = try container.decodeIfPresent(String.self, forKey: .id)

        switch event {
        case .scanResult:
            payload = .scanResult(try container.decode(ScanResultPayload.self, forKey: .payload))
        case .connectionState:
            payload = .connectionState(try container.decode(ConnectionStatePayload.self, forKey: .payload))
        case .midiInbound:
            payload = .midiInbound(try container.decode(MIDIInboundPayload.self, forKey: .payload))
        case .deviceProfile:
            payload = .deviceProfile(try container.decode(DeviceProfilePayload.self, forKey: .payload))
        case .helperHealth:
            payload = .helperHealth(try container.decode(HelperHealthPayload.self, forKey: .payload))
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(protocolVersion, forKey: .protocolVersion)
        try container.encode(kind, forKey: .kind)
        try container.encode(timestamp, forKey: .timestamp)
        try container.encode(event, forKey: .event)
        try container.encodeIfPresent(id, forKey: .id)

        switch payload {
        case let .scanResult(value):
            try container.encode(value, forKey: .payload)
        case let .connectionState(value):
            try container.encode(value, forKey: .payload)
        case let .midiInbound(value):
            try container.encode(value, forKey: .payload)
        case let .deviceProfile(value):
            try container.encode(value, forKey: .payload)
        case let .helperHealth(value):
            try container.encode(value, forKey: .payload)
        }
    }
}
