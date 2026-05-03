import Foundation
import MightierCore

enum MightierBLEConstants {
    static let midiServiceUUID = MightyAirProfile.midiServiceUUIDConstant.lowercased()
    static let midiCharacteristicUUID = MightyAirProfile.midiCharacteristicUUIDConstant.lowercased()
}

enum BLECentralState: Equatable, Sendable {
    case unknown
    case resetting
    case unsupported
    case unauthorized
    case poweredOff
    case poweredOn
}

struct BLECharacteristicProperties: OptionSet, Equatable, Sendable {
    let rawValue: Int

    init(rawValue: Int) {
        self.rawValue = rawValue
    }

    static let notify = BLECharacteristicProperties(rawValue: 1 << 0)
    static let write = BLECharacteristicProperties(rawValue: 1 << 1)
    static let writeWithoutResponse = BLECharacteristicProperties(rawValue: 1 << 2)
}

enum BLECharacteristicWriteType: Equatable, Hashable, Sendable {
    case withResponse
    case withoutResponse
}

protocol CharacteristicRepresenting: AnyObject {
    var uuidString: String { get }
    var properties: BLECharacteristicProperties { get }
    var isNotifying: Bool { get }
}

protocol ServiceRepresenting: AnyObject {
    var uuidString: String { get }
    var characteristics: [CharacteristicRepresenting] { get }
}

protocol PeripheralRepresenting: AnyObject {
    var identifier: UUID { get }
    var name: String? { get }
    var services: [ServiceRepresenting] { get }
    var delegate: PeripheralEventing? { get set }

    func discoverServices(_ serviceUUIDs: [String])
    func discoverCharacteristics(_ characteristicUUIDs: [String], for service: ServiceRepresenting)
    func setNotifyValue(_ enabled: Bool, for characteristic: CharacteristicRepresenting) -> Bool
    func maximumWriteValueLength(for type: BLECharacteristicWriteType) -> Int
    func writeValue(_ data: Data, for characteristic: CharacteristicRepresenting, type: BLECharacteristicWriteType)
}

protocol CentralManaging: AnyObject {
    var state: BLECentralState { get }
    var delegate: CentralManagerEventing? { get set }

    func scanForPeripherals(withServices serviceUUIDs: [String], allowDuplicates: Bool)
    func stopScan()
    func connect(_ peripheral: PeripheralRepresenting)
    func cancelPeripheralConnection(_ peripheral: PeripheralRepresenting)
}

protocol CentralManagerEventing: AnyObject {
    func centralManagerDidUpdateState(_ central: CentralManaging)
    func centralManager(_ central: CentralManaging, didDiscover peripheral: PeripheralRepresenting, advertisementName: String?, rssi: Int)
    func centralManager(_ central: CentralManaging, didConnect peripheral: PeripheralRepresenting)
    func centralManager(_ central: CentralManaging, didFailToConnect peripheral: PeripheralRepresenting, error: Error?)
    func centralManager(_ central: CentralManaging, didDisconnectPeripheral peripheral: PeripheralRepresenting, error: Error?)
}

protocol PeripheralEventing: AnyObject {
    func peripheral(_ peripheral: PeripheralRepresenting, didDiscoverServices error: Error?)
    func peripheral(_ peripheral: PeripheralRepresenting, didDiscoverCharacteristicsFor service: ServiceRepresenting, error: Error?)
    func peripheral(_ peripheral: PeripheralRepresenting, didUpdateNotificationStateFor characteristic: CharacteristicRepresenting, error: Error?)
    func peripheral(_ peripheral: PeripheralRepresenting, didUpdateValueFor characteristic: CharacteristicRepresenting, data: Data?, error: Error?)
}

protocol BLEScheduledTask: AnyObject {
    func cancel()
}

protocol BLEScheduler: AnyObject {
    @discardableResult
    func schedule(after interval: TimeInterval, _ action: @escaping () -> Void) -> BLEScheduledTask
}

final class DispatchBLEScheduler: BLEScheduler {
    func schedule(after interval: TimeInterval, _ action: @escaping () -> Void) -> BLEScheduledTask {
        let workItem = DispatchWorkItem(block: action)
        DispatchQueue.main.asyncAfter(deadline: .now() + interval, execute: workItem)
        return DispatchScheduledTask(workItem: workItem)
    }
}

private final class DispatchScheduledTask: BLEScheduledTask {
    private let workItem: DispatchWorkItem

    init(workItem: DispatchWorkItem) {
        self.workItem = workItem
    }

    func cancel() {
        workItem.cancel()
    }
}

struct BLEDeviceScanResult: Equatable, Sendable {
    let name: String
    let id: UUID
    let rssi: Int
}

enum BLEManagerState: Equatable, Sendable {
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

    var message: String {
        switch self {
        case let .poweredOn(message), let .poweredOff(message), let .unauthorized(message), let .unsupported(message),
             let .resetting(message), let .scanning(message, _), let .connecting(message, _), let .discovering(message, _),
             let .connected(message, _), let .disconnected(message):
            message
        }
    }
}

enum BLEManagerError: Error, Equatable, Sendable {
    case bluetoothUnavailable(BLECentralState)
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
    case writeFailed(String)
    case midiQueueFull(Int)

    var message: String {
        switch self {
        case let .bluetoothUnavailable(state):
            "Bluetooth is not available: \(state)."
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
        case let .writeFailed(reason):
            "MIDI write failed: \(reason)."
        case let .midiQueueFull(capacity):
            "MIDI write queue reached its capacity of \(capacity) operations."
        }
    }
}

extension BLEManagerState {
    var protocolState: ConnectionState {
        switch self {
        case .poweredOn: .poweredOn
        case .poweredOff: .poweredOff
        case .unauthorized: .unauthorized
        case .unsupported: .unsupported
        case .resetting: .resetting
        case .scanning: .scanning
        case .connecting: .connecting
        case .discovering: .discovering
        case .connected: .connected
        case .disconnected: .disconnected
        }
    }

    var deviceReference: DeviceReference? {
        switch self {
        case let .connecting(_, device), let .discovering(_, device), let .connected(_, device):
            DeviceReference(id: device.id.uuidString, name: device.name)
        default:
            nil
        }
    }
}

extension BLEManagerError {
    var protocolError: ProtocolErrorEnvelope {
        ProtocolErrorEnvelope(code: protocolCode, message: message, retryable: isRetryable, details: nil)
    }

    private var protocolCode: ProtocolErrorCode {
        switch self {
        case .bluetoothUnavailable(.poweredOff): .blePoweredOff
        case .bluetoothUnavailable(.unauthorized): .bleUnauthorized
        case .scanRequiresPoweredOn, .scanTimedOut, .unknownPeripheral, .missingMIDIService, .missingMIDICharacteristic,
             .midiCharacteristicMissingWriteSupport, .notificationEnablementFailed, .discoveryFailed:
            .bleDeviceNotFound
        case .connectionTimedOut:
            .requestTimeout
        case .connectionFailed, .disconnected, .bluetoothUnavailable:
            .bleConnectionFailed
        case .writeFailed:
            .bleWriteFailed
        case .midiQueueFull:
            .midiQueueFull
        }
    }

    private var isRetryable: Bool {
        switch self {
        case .bluetoothUnavailable(.unauthorized), .bluetoothUnavailable(.unsupported): false
        default: true
        }
    }
}
