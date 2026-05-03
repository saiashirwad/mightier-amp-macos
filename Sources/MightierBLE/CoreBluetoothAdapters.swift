import CoreBluetooth
import Foundation

public final class CoreBluetoothCentralManager: NSObject, CentralManaging {
    private let centralManager: CBCentralManager
    public weak var delegate: CentralManagerEventing?

    public var state: BLECentralState {
        centralManager.state.bleState
    }

    public override convenience init() {
        self.init(queue: .main)
    }

    public init(queue: DispatchQueue?) {
        self.centralManager = CBCentralManager(delegate: nil, queue: queue)
        super.init()
        self.centralManager.delegate = self
    }

    public func scanForPeripherals(withServices serviceUUIDs: [String], allowDuplicates: Bool) {
        let uuids = serviceUUIDs.map(CBUUID.init(string:))
        centralManager.scanForPeripherals(
            withServices: uuids,
            options: [CBCentralManagerScanOptionAllowDuplicatesKey: allowDuplicates]
        )
    }

    public func stopScan() {
        centralManager.stopScan()
    }

    public func connect(_ peripheral: PeripheralRepresenting) {
        guard let peripheral = peripheral as? CoreBluetoothPeripheral else { return }
        centralManager.connect(peripheral.cbPeripheral)
    }

    public func cancelPeripheralConnection(_ peripheral: PeripheralRepresenting) {
        guard let peripheral = peripheral as? CoreBluetoothPeripheral else { return }
        centralManager.cancelPeripheralConnection(peripheral.cbPeripheral)
    }
}

extension CoreBluetoothCentralManager: CBCentralManagerDelegate {
    public func centralManagerDidUpdateState(_ central: CBCentralManager) {
        delegate?.centralManagerDidUpdateState(self)
    }

    public func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        let advertisementName = advertisementData[CBAdvertisementDataLocalNameKey] as? String
        delegate?.centralManager(
            self,
            didDiscover: CoreBluetoothPeripheral(peripheral: peripheral),
            advertisementName: advertisementName,
            rssi: RSSI.intValue
        )
    }

    public func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        delegate?.centralManager(self, didConnect: CoreBluetoothPeripheral(peripheral: peripheral))
    }

    public func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        delegate?.centralManager(self, didFailToConnect: CoreBluetoothPeripheral(peripheral: peripheral), error: error)
    }

    public func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        delegate?.centralManager(self, didDisconnectPeripheral: CoreBluetoothPeripheral(peripheral: peripheral), error: error)
    }
}

public final class CoreBluetoothPeripheral: NSObject, PeripheralRepresenting {
    let cbPeripheral: CBPeripheral
    public weak var delegate: PeripheralEventing?

    public var identifier: UUID { cbPeripheral.identifier }
    public var name: String? { cbPeripheral.name }
    public var services: [ServiceRepresenting] {
        cbPeripheral.services?.map(CoreBluetoothService.init(service:)) ?? []
    }

    init(peripheral: CBPeripheral) {
        self.cbPeripheral = peripheral
        super.init()
        self.cbPeripheral.delegate = self
    }

    public func discoverServices(_ serviceUUIDs: [String]) {
        cbPeripheral.discoverServices(serviceUUIDs.map(CBUUID.init(string:)))
    }

    public func discoverCharacteristics(_ characteristicUUIDs: [String], for service: ServiceRepresenting) {
        guard let service = service as? CoreBluetoothService else { return }
        cbPeripheral.discoverCharacteristics(characteristicUUIDs.map(CBUUID.init(string:)), for: service.cbService)
    }

    public func setNotifyValue(_ enabled: Bool, for characteristic: CharacteristicRepresenting) -> Bool {
        guard characteristic.properties.contains(.notify), let characteristic = characteristic as? CoreBluetoothCharacteristic else {
            return false
        }
        cbPeripheral.setNotifyValue(enabled, for: characteristic.cbCharacteristic)
        return true
    }

    public func maximumWriteValueLength(for type: BLECharacteristicWriteType) -> Int {
        cbPeripheral.maximumWriteValueLength(for: type.cbWriteType)
    }

    public func writeValue(_ data: Data, for characteristic: CharacteristicRepresenting, type: BLECharacteristicWriteType) {
        guard let characteristic = characteristic as? CoreBluetoothCharacteristic else { return }
        cbPeripheral.writeValue(data, for: characteristic.cbCharacteristic, type: type.cbWriteType)
    }
}

extension CoreBluetoothPeripheral: CBPeripheralDelegate {
    public func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        delegate?.peripheral(self, didDiscoverServices: error)
    }

    public func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        delegate?.peripheral(self, didDiscoverCharacteristicsFor: CoreBluetoothService(service: service), error: error)
    }

    public func peripheral(_ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic, error: Error?) {
        delegate?.peripheral(
            self,
            didUpdateNotificationStateFor: CoreBluetoothCharacteristic(characteristic: characteristic),
            error: error
        )
    }
}

public final class CoreBluetoothService: ServiceRepresenting {
    let cbService: CBService

    public var uuidString: String { cbService.uuid.uuidString.lowercased() }
    public var characteristics: [CharacteristicRepresenting] {
        cbService.characteristics?.map(CoreBluetoothCharacteristic.init(characteristic:)) ?? []
    }

    init(service: CBService) {
        self.cbService = service
    }
}

public final class CoreBluetoothCharacteristic: CharacteristicRepresenting {
    let cbCharacteristic: CBCharacteristic

    public var uuidString: String { cbCharacteristic.uuid.uuidString.lowercased() }
    public var properties: BLECharacteristicProperties { cbCharacteristic.properties.bleProperties }
    public var isNotifying: Bool { cbCharacteristic.isNotifying }

    init(characteristic: CBCharacteristic) {
        self.cbCharacteristic = characteristic
    }
}

private extension CBManagerState {
    var bleState: BLECentralState {
        switch self {
        case .unknown:
            .unknown
        case .resetting:
            .resetting
        case .unsupported:
            .unsupported
        case .unauthorized:
            .unauthorized
        case .poweredOff:
            .poweredOff
        case .poweredOn:
            .poweredOn
        @unknown default:
            .unknown
        }
    }
}

private extension CBCharacteristicProperties {
    var bleProperties: BLECharacteristicProperties {
        var result: BLECharacteristicProperties = []
        if contains(.notify) { result.insert(.notify) }
        if contains(.write) { result.insert(.write) }
        if contains(.writeWithoutResponse) { result.insert(.writeWithoutResponse) }
        return result
    }
}

private extension BLECharacteristicWriteType {
    var cbWriteType: CBCharacteristicWriteType {
        switch self {
        case .withResponse:
            .withResponse
        case .withoutResponse:
            .withoutResponse
        }
    }
}
