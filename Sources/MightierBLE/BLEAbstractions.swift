import Foundation

public enum BLECentralState: Equatable, Sendable {
    case unknown
    case resetting
    case unsupported
    case unauthorized
    case poweredOff
    case poweredOn
}

public struct BLECharacteristicProperties: OptionSet, Equatable, Sendable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let notify = BLECharacteristicProperties(rawValue: 1 << 0)
    public static let write = BLECharacteristicProperties(rawValue: 1 << 1)
    public static let writeWithoutResponse = BLECharacteristicProperties(rawValue: 1 << 2)
}

public protocol CharacteristicRepresenting: AnyObject {
    var uuidString: String { get }
    var properties: BLECharacteristicProperties { get }
    var isNotifying: Bool { get }
}

public protocol ServiceRepresenting: AnyObject {
    var uuidString: String { get }
    var characteristics: [CharacteristicRepresenting] { get }
}

public protocol PeripheralRepresenting: AnyObject {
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

public enum BLECharacteristicWriteType: Equatable, Sendable {
    case withResponse
    case withoutResponse
}

public protocol CentralManaging: AnyObject {
    var state: BLECentralState { get }
    var delegate: CentralManagerEventing? { get set }

    func scanForPeripherals(withServices serviceUUIDs: [String], allowDuplicates: Bool)
    func stopScan()
    func connect(_ peripheral: PeripheralRepresenting)
    func cancelPeripheralConnection(_ peripheral: PeripheralRepresenting)
}

public protocol BLEScanning: AnyObject {
    func startScan(timeout: TimeInterval)
    func stopScan()
}

public protocol BLEConnectionManaging: AnyObject {
    func connect(to id: UUID, timeout: TimeInterval)
    func disconnect()
}

public protocol CentralManagerEventing: AnyObject {
    func centralManagerDidUpdateState(_ central: CentralManaging)
    func centralManager(_ central: CentralManaging, didDiscover peripheral: PeripheralRepresenting, advertisementName: String?, rssi: Int)
    func centralManager(_ central: CentralManaging, didConnect peripheral: PeripheralRepresenting)
    func centralManager(_ central: CentralManaging, didFailToConnect peripheral: PeripheralRepresenting, error: Error?)
    func centralManager(_ central: CentralManaging, didDisconnectPeripheral peripheral: PeripheralRepresenting, error: Error?)
}

public protocol PeripheralEventing: AnyObject {
    func peripheral(_ peripheral: PeripheralRepresenting, didDiscoverServices error: Error?)
    func peripheral(_ peripheral: PeripheralRepresenting, didDiscoverCharacteristicsFor service: ServiceRepresenting, error: Error?)
    func peripheral(_ peripheral: PeripheralRepresenting, didUpdateNotificationStateFor characteristic: CharacteristicRepresenting, error: Error?)
}
