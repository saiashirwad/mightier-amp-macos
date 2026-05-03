import CoreBluetooth
import Foundation

final class CoreBluetoothCentralManager: NSObject, CentralManaging {
    private let centralManager: CBCentralManager
    weak var delegate: CentralManagerEventing?

    var state: BLECentralState {
        centralManager.state.bleState
    }

    override convenience init() {
        self.init(queue: .main)
    }

    init(queue: DispatchQueue?) {
        self.centralManager = CBCentralManager(delegate: nil, queue: queue)
        super.init()
        self.centralManager.delegate = self
    }

    func scanForPeripherals(withServices serviceUUIDs: [String], allowDuplicates: Bool) {
        centralManager.scanForPeripherals(
            withServices: serviceUUIDs.map(CBUUID.init(string:)),
            options: [CBCentralManagerScanOptionAllowDuplicatesKey: allowDuplicates]
        )
    }

    func stopScan() {
        centralManager.stopScan()
    }

    func connect(_ peripheral: PeripheralRepresenting) {
        guard let peripheral = peripheral as? CoreBluetoothPeripheral else { return }
        centralManager.connect(peripheral.cbPeripheral)
    }

    func cancelPeripheralConnection(_ peripheral: PeripheralRepresenting) {
        guard let peripheral = peripheral as? CoreBluetoothPeripheral else { return }
        centralManager.cancelPeripheralConnection(peripheral.cbPeripheral)
    }
}

extension CoreBluetoothCentralManager: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        delegate?.centralManagerDidUpdateState(self)
    }

    func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        delegate?.centralManager(
            self,
            didDiscover: CoreBluetoothPeripheral(peripheral: peripheral),
            advertisementName: advertisementData[CBAdvertisementDataLocalNameKey] as? String,
            rssi: RSSI.intValue
        )
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        delegate?.centralManager(self, didConnect: CoreBluetoothPeripheral(peripheral: peripheral))
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        delegate?.centralManager(self, didFailToConnect: CoreBluetoothPeripheral(peripheral: peripheral), error: error)
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        delegate?.centralManager(self, didDisconnectPeripheral: CoreBluetoothPeripheral(peripheral: peripheral), error: error)
    }
}

final class CoreBluetoothPeripheral: NSObject, PeripheralRepresenting {
    let cbPeripheral: CBPeripheral
    weak var delegate: PeripheralEventing?

    var identifier: UUID { cbPeripheral.identifier }
    var name: String? { cbPeripheral.name }
    var services: [ServiceRepresenting] {
        cbPeripheral.services?.map(CoreBluetoothService.init(service:)) ?? []
    }

    init(peripheral: CBPeripheral) {
        self.cbPeripheral = peripheral
        super.init()
        self.cbPeripheral.delegate = self
    }

    func discoverServices(_ serviceUUIDs: [String]) {
        cbPeripheral.discoverServices(serviceUUIDs.map(CBUUID.init(string:)))
    }

    func discoverCharacteristics(_ characteristicUUIDs: [String], for service: ServiceRepresenting) {
        guard let service = service as? CoreBluetoothService else { return }
        cbPeripheral.discoverCharacteristics(characteristicUUIDs.map(CBUUID.init(string:)), for: service.cbService)
    }

    func setNotifyValue(_ enabled: Bool, for characteristic: CharacteristicRepresenting) -> Bool {
        guard characteristic.properties.contains(.notify), let characteristic = characteristic as? CoreBluetoothCharacteristic else {
            return false
        }
        cbPeripheral.setNotifyValue(enabled, for: characteristic.cbCharacteristic)
        return true
    }

    func maximumWriteValueLength(for type: BLECharacteristicWriteType) -> Int {
        cbPeripheral.maximumWriteValueLength(for: type.cbWriteType)
    }

    func writeValue(_ data: Data, for characteristic: CharacteristicRepresenting, type: BLECharacteristicWriteType) {
        guard let characteristic = characteristic as? CoreBluetoothCharacteristic else { return }
        cbPeripheral.writeValue(data, for: characteristic.cbCharacteristic, type: type.cbWriteType)
    }
}

extension CoreBluetoothPeripheral: CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        delegate?.peripheral(self, didDiscoverServices: error)
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        delegate?.peripheral(self, didDiscoverCharacteristicsFor: CoreBluetoothService(service: service), error: error)
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic, error: Error?) {
        delegate?.peripheral(
            self,
            didUpdateNotificationStateFor: CoreBluetoothCharacteristic(characteristic: characteristic),
            error: error
        )
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        delegate?.peripheral(
            self,
            didUpdateValueFor: CoreBluetoothCharacteristic(characteristic: characteristic),
            data: characteristic.value,
            error: error
        )
    }
}

final class CoreBluetoothService: ServiceRepresenting {
    let cbService: CBService

    var uuidString: String { cbService.uuid.uuidString.lowercased() }
    var characteristics: [CharacteristicRepresenting] {
        cbService.characteristics?.map(CoreBluetoothCharacteristic.init(characteristic:)) ?? []
    }

    init(service: CBService) {
        self.cbService = service
    }
}

final class CoreBluetoothCharacteristic: CharacteristicRepresenting {
    let cbCharacteristic: CBCharacteristic

    var uuidString: String { cbCharacteristic.uuid.uuidString.lowercased() }
    var properties: BLECharacteristicProperties { cbCharacteristic.properties.bleProperties }
    var isNotifying: Bool { cbCharacteristic.isNotifying }

    init(characteristic: CBCharacteristic) {
        self.cbCharacteristic = characteristic
    }
}

private extension CBManagerState {
    var bleState: BLECentralState {
        switch self {
        case .unknown: .unknown
        case .resetting: .resetting
        case .unsupported: .unsupported
        case .unauthorized: .unauthorized
        case .poweredOff: .poweredOff
        case .poweredOn: .poweredOn
        @unknown default: .unknown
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
        case .withResponse: .withResponse
        case .withoutResponse: .withoutResponse
        }
    }
}
