import Foundation
import MightierCore

public struct BLEDeviceScanResult: Equatable, Sendable {
    public let name: String
    public let id: UUID
    public let rssi: Int

    public init(name: String, id: UUID, rssi: Int) {
        self.name = name
        self.id = id
        self.rssi = rssi
    }
}

public enum BLEManagerState: Equatable, Sendable {
    case poweredOn(message: String)
    case poweredOff(message: String)
    case unauthorized(message: String)
    case unsupported(message: String)
    case resetting(message: String)
    case scanning(message: String, devices: [BLEDeviceScanResult])
    case connecting(message: String, device: BLEDeviceScanResult)
    case discovering(message: String, device: BLEDeviceScanResult)
    case connected(message: String, device: BLEDeviceScanResult)
    case disconnected(message: String)

    public var message: String {
        switch self {
        case let .poweredOn(message), let .poweredOff(message), let .unauthorized(message), let .unsupported(message),
             let .resetting(message), let .scanning(message, _), let .connecting(message, _), let .discovering(message, _),
             let .connected(message, _), let .disconnected(message):
            message
        }
    }
}

public enum BLEManagerError: Error, Equatable, Sendable {
    case bluetoothUnavailable
    case scanRequiresPoweredOn
    case scanTimedOut
    case unknownPeripheral(UUID)
    case connectionTimedOut(UUID)
    case connectionFailed(UUID, String)
    case disconnected(UUID, String)
    case missingMIDIService(UUID)
    case missingMIDICharacteristic(UUID)
    case midiCharacteristicMissingWriteSupport(UUID)
    case notificationEnablementFailed(UUID)
    case discoveryFailed(UUID, String)

    public var message: String {
        switch self {
        case .bluetoothUnavailable:
            "Bluetooth is unavailable."
        case .scanRequiresPoweredOn:
            "Bluetooth must be powered on before scanning."
        case .scanTimedOut:
            "No Mighty MIDI devices were found before the scan timed out."
        case let .unknownPeripheral(id):
            "No scanned peripheral matches \(id.uuidString)."
        case let .connectionTimedOut(id):
            "Connection to \(id.uuidString) timed out."
        case let .connectionFailed(id, reason):
            "Connection to \(id.uuidString) failed: \(reason)."
        case let .disconnected(id, reason):
            "Disconnected from \(id.uuidString): \(reason)."
        case let .missingMIDIService(id):
            "Device \(id.uuidString) did not expose the Mighty MIDI service."
        case let .missingMIDICharacteristic(id):
            "Device \(id.uuidString) did not expose the Mighty MIDI characteristic."
        case let .midiCharacteristicMissingWriteSupport(id):
            "Device \(id.uuidString) MIDI characteristic cannot write MIDI data."
        case let .notificationEnablementFailed(id):
            "Device \(id.uuidString) could not enable MIDI notifications."
        case let .discoveryFailed(id, reason):
            "Service discovery for \(id.uuidString) failed: \(reason)."
        }
    }
}

public enum MightierBLEConstants {
    public static let midiServiceUUID = MightyAirProfile.midiServiceUUIDConstant.lowercased()
    public static let midiCharacteristicUUID = MightyAirProfile.midiCharacteristicUUIDConstant.lowercased()
}
