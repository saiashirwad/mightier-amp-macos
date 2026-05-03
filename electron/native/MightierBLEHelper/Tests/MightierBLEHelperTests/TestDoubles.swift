import Foundation
@testable import MightierBLEHelper

func connect(
    manager: BLEManager,
    central: FakeCentral,
    peripheral: FakePeripheral,
    service: FakeService,
    characteristic: FakeCharacteristic
) {
    manager.startScan(timeout: 5)
    central.emitDiscovery(peripheral: peripheral, advertisementName: nil, rssi: -45)
    manager.connect(to: peripheral.identifier, timeout: 5)
    central.emitConnected(peripheral)
    peripheral.emitServicesDiscovered()
    peripheral.emitCharacteristicsDiscovered(for: service)
    characteristic.isNotifying = true
    peripheral.emitNotificationUpdated(for: characteristic)
}

func commandRequest(id: String, payload: CommandPayload) -> AnyCommandRequest {
    AnyCommandRequest(
        protocolVersion: .v1,
        kind: .request,
        timestamp: Date(timeIntervalSinceReferenceDate: 0),
        id: id,
        command: commandType(for: payload),
        metadata: nil,
        payload: payload
    )
}

func response(id: String, in messages: [ProtocolMessage]) -> ResponseMessage? {
    for message in messages {
        if case let .response(response) = message, response.id == id {
            return response
        }
    }
    return nil
}

private func commandType(for payload: CommandPayload) -> CommandType {
    switch payload {
    case .scanStart: .scanStart
    case .scanStop: .scanStop
    case .connect: .connect
    case .disconnect: .disconnect
    case .parameterCommit: .parameterCommit
    case .channelSelect: .channelSelect
    case .presetRead: .presetRead
    case .presetWrite: .presetWrite
    case .requestCancel: .requestCancel
    case .helperShutdown: .helperShutdown
    }
}

final class FakeCentral: CentralManaging {
    struct ScanRequest: Equatable {
        let serviceUUIDs: [String]
        let allowDuplicates: Bool
    }

    var state: BLECentralState
    weak var delegate: CentralManagerEventing?
    private(set) var scanRequests: [ScanRequest] = []
    private(set) var stopScanCount = 0
    private(set) var connectedPeripheralIDs: [UUID] = []
    private(set) var cancelledPeripheralIDs: [UUID] = []

    init(state: BLECentralState) {
        self.state = state
    }

    func scanForPeripherals(withServices serviceUUIDs: [String], allowDuplicates: Bool) {
        scanRequests.append(ScanRequest(serviceUUIDs: serviceUUIDs, allowDuplicates: allowDuplicates))
    }

    func stopScan() {
        stopScanCount += 1
    }

    func connect(_ peripheral: PeripheralRepresenting) {
        connectedPeripheralIDs.append(peripheral.identifier)
    }

    func cancelPeripheralConnection(_ peripheral: PeripheralRepresenting) {
        cancelledPeripheralIDs.append(peripheral.identifier)
    }

    func emitDiscovery(peripheral: PeripheralRepresenting, advertisementName: String?, rssi: Int) {
        delegate?.centralManager(self, didDiscover: peripheral, advertisementName: advertisementName, rssi: rssi)
    }

    func emitConnected(_ peripheral: PeripheralRepresenting) {
        delegate?.centralManager(self, didConnect: peripheral)
    }

    func emitDisconnected(_ peripheral: PeripheralRepresenting, error: Error?) {
        delegate?.centralManager(self, didDisconnectPeripheral: peripheral, error: error)
    }
}

final class FakePeripheral: PeripheralRepresenting {
    struct Write: Equatable {
        let bytes: [UInt8]
        let characteristicUUID: String
        let type: BLECharacteristicWriteType
    }

    let identifier: UUID
    let name: String?
    var services: [ServiceRepresenting]
    weak var delegate: PeripheralEventing?
    var shouldSubmitNotificationRequest = true
    var maximumWriteLengths: [BLECharacteristicWriteType: Int] = [.withResponse: 512, .withoutResponse: 512]
    private(set) var discoveredServiceUUIDs: [String] = []
    private(set) var discoveredCharacteristicUUIDs: [String] = []
    private(set) var notifiedCharacteristicUUIDs: [String] = []
    private(set) var writes: [Write] = []

    init(id: UUID, name: String?, services: [ServiceRepresenting] = []) {
        self.identifier = id
        self.name = name
        self.services = services
    }

    func discoverServices(_ serviceUUIDs: [String]) {
        discoveredServiceUUIDs.append(contentsOf: serviceUUIDs)
    }

    func discoverCharacteristics(_ characteristicUUIDs: [String], for service: ServiceRepresenting) {
        discoveredCharacteristicUUIDs.append(contentsOf: characteristicUUIDs)
    }

    func setNotifyValue(_ enabled: Bool, for characteristic: CharacteristicRepresenting) -> Bool {
        if enabled, shouldSubmitNotificationRequest {
            notifiedCharacteristicUUIDs.append(characteristic.uuidString)
            return true
        }
        return false
    }

    func maximumWriteValueLength(for type: BLECharacteristicWriteType) -> Int {
        maximumWriteLengths[type] ?? 0
    }

    func writeValue(_ data: Data, for characteristic: CharacteristicRepresenting, type: BLECharacteristicWriteType) {
        writes.append(Write(bytes: Array(data), characteristicUUID: characteristic.uuidString, type: type))
    }

    func emitServicesDiscovered(error: Error? = nil) {
        delegate?.peripheral(self, didDiscoverServices: error)
    }

    func emitCharacteristicsDiscovered(for service: ServiceRepresenting, error: Error? = nil) {
        delegate?.peripheral(self, didDiscoverCharacteristicsFor: service, error: error)
    }

    func emitNotificationUpdated(for characteristic: CharacteristicRepresenting, error: Error? = nil) {
        delegate?.peripheral(self, didUpdateNotificationStateFor: characteristic, error: error)
    }
}

final class FakeService: ServiceRepresenting {
    let uuidString: String
    let characteristics: [CharacteristicRepresenting]

    init(uuidString: String, characteristics: [CharacteristicRepresenting]) {
        self.uuidString = uuidString
        self.characteristics = characteristics
    }
}

final class FakeCharacteristic: CharacteristicRepresenting {
    let uuidString: String
    let properties: BLECharacteristicProperties
    var isNotifying = false

    init(uuidString: String, properties: BLECharacteristicProperties) {
        self.uuidString = uuidString
        self.properties = properties
    }
}

final class TestScheduler: BLEScheduler {
    private var tasks: [TestScheduledTask] = []
    private let clock: TestMIDIWriteClock?
    private(set) var scheduledIntervals: [TimeInterval] = []

    init(clock: TestMIDIWriteClock? = nil) {
        self.clock = clock
    }

    func schedule(after interval: TimeInterval, _ action: @escaping () -> Void) -> BLEScheduledTask {
        let task = TestScheduledTask(action: action)
        scheduledIntervals.append(interval)
        tasks.append(task)
        return task
    }

    func runNext() {
        while !tasks.isEmpty {
            let task = tasks.removeFirst()
            if let clock {
                clock.advance(by: scheduledIntervals.removeFirst())
            }
            if task.run() { return }
        }
    }
}

final class TestMIDIWriteClock: MIDIWriteClock {
    private(set) var now: TimeInterval = 0

    func advance(by interval: TimeInterval) {
        now += interval
    }
}

final class TestScheduledTask: BLEScheduledTask {
    private let action: () -> Void
    private var isCancelled = false

    init(action: @escaping () -> Void) {
        self.action = action
    }

    func cancel() {
        isCancelled = true
    }

    func run() -> Bool {
        guard !isCancelled else { return false }
        action()
        return true
    }
}

struct TestError: LocalizedError {
    let errorDescription: String?

    init(_ message: String) {
        self.errorDescription = message
    }
}
