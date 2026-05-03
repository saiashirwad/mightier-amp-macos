import Foundation

enum ProtocolVersion: String, Codable, Sendable {
    case v1 = "1.0.0"
}

enum ProtocolErrorCode: String, Codable, Sendable {
    case protocolVersionMismatch = "PROTOCOL_VERSION_MISMATCH"
    case protocolMalformedJSON = "PROTOCOL_MALFORMED_JSON"
    case blePoweredOff = "BLE_POWERED_OFF"
    case bleUnauthorized = "BLE_UNAUTHORIZED"
    case bleDeviceNotFound = "BLE_DEVICE_NOT_FOUND"
    case bleConnectionFailed = "BLE_CONNECTION_FAILED"
    case bleWriteFailed = "BLE_WRITE_FAILED"
    case midiQueueFull = "MIDI_QUEUE_FULL"
    case helperCrashed = "HELPER_CRASHED"
    case helperRestartExhausted = "HELPER_RESTART_EXHAUSTED"
    case requestCancelled = "REQUEST_CANCELLED"
    case requestTimeout = "REQUEST_TIMEOUT"
    case helperShuttingDown = "HELPER_SHUTTING_DOWN"
}

struct ProtocolErrorEnvelope: Codable, Equatable, Sendable {
    let code: ProtocolErrorCode
    let message: String
    let retryable: Bool
    let details: [String: JSONValue]?
}

enum ProtocolDecodeError: Error, Equatable, Sendable {
    case malformedLine(String)
    case versionMismatch(String?)
    case unsupportedKind(String?)
}
