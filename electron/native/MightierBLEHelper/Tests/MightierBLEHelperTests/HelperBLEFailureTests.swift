import Foundation
import Testing
@testable import MightierBLEHelper

@Test func permissionDeniedStateRejectsScanAndEmitsUnauthorizedProtocolError() {
    let central = FakeCentral(state: .unauthorized)
    let manager = BLEManager(central: central, scheduler: TestScheduler())
    var errors: [BLEManagerError] = []
    manager.onError = { errors.append($0) }

    manager.startScan(timeout: 1)

    #expect(central.scanRequests.isEmpty)
    #expect(errors == [.bluetoothUnavailable(.unauthorized)])
    #expect(manager.lastError == .bluetoothUnavailable(.unauthorized))
    #expect(manager.state == .unauthorized(message: "Bluetooth permission is required to connect to the amplifier."))
    #expect(manager.lastError?.protocolError.code == .bleUnauthorized)
}

@Test func bluetoothPoweredOffStateRejectsScanAndEmitsPoweredOffProtocolError() {
    let central = FakeCentral(state: .poweredOff)
    let manager = BLEManager(central: central, scheduler: TestScheduler())

    manager.startScan(timeout: 1)

    #expect(central.scanRequests.isEmpty)
    #expect(manager.lastError == .bluetoothUnavailable(.poweredOff))
    #expect(manager.state == .poweredOff(message: "Bluetooth is powered off."))
    #expect(manager.lastError?.protocolError.code == .blePoweredOff)
}

@Test func centralStateChangeToPoweredOffStopsScanAndClearsConnection() {
    let central = FakeCentral(state: .poweredOn)
    let scheduler = TestScheduler()
    let manager = BLEManager(central: central, scheduler: scheduler)

    manager.startScan(timeout: 5)
    central.state = .poweredOff
    central.delegate?.centralManagerDidUpdateState(central)
    scheduler.runNext()

    #expect(central.stopScanCount == 1)
    #expect(manager.state == .poweredOff(message: "Bluetooth is powered off."))
    #expect(manager.lastError == nil)
}

@Test func missingMIDIServiceCancelsConnectionAndReportsDeviceNotFound() {
    let central = FakeCentral(state: .poweredOn)
    let manager = BLEManager(central: central, scheduler: TestScheduler())
    let peripheral = FakePeripheral(id: UUID(), name: "NUX MIGHTY AIR", services: [])

    manager.startScan(timeout: 5)
    central.emitDiscovery(peripheral: peripheral, advertisementName: nil, rssi: -45)
    manager.connect(to: peripheral.identifier, timeout: 5)
    central.emitConnected(peripheral)
    peripheral.emitServicesDiscovered()

    #expect(central.cancelledPeripheralIDs == [peripheral.identifier])
    #expect(manager.lastError == .missingMIDIService(peripheral.identifier))
    #expect(manager.lastError?.protocolError.code == .bleDeviceNotFound)
    #expect(manager.state == .disconnected(message: BLEManagerError.missingMIDIService(peripheral.identifier).message))
}

@Test func missingMIDICharacteristicCancelsConnectionAndReportsDeviceNotFound() {
    let central = FakeCentral(state: .poweredOn)
    let manager = BLEManager(central: central, scheduler: TestScheduler())
    let service = FakeService(uuidString: MightierBLEConstants.midiServiceUUID, characteristics: [])
    let peripheral = FakePeripheral(id: UUID(), name: "NUX MIGHTY AIR", services: [service])

    manager.startScan(timeout: 5)
    central.emitDiscovery(peripheral: peripheral, advertisementName: nil, rssi: -45)
    manager.connect(to: peripheral.identifier, timeout: 5)
    central.emitConnected(peripheral)
    peripheral.emitServicesDiscovered()
    peripheral.emitCharacteristicsDiscovered(for: service)

    #expect(central.cancelledPeripheralIDs == [peripheral.identifier])
    #expect(manager.lastError == .missingMIDICharacteristic(peripheral.identifier))
    #expect(manager.lastError?.protocolError.code == .bleDeviceNotFound)
    #expect(manager.state == .disconnected(message: BLEManagerError.missingMIDICharacteristic(peripheral.identifier).message))
}

@Test func midiCharacteristicWithoutWriteSupportIsRejectedBeforeNotifications() {
    let central = FakeCentral(state: .poweredOn)
    let manager = BLEManager(central: central, scheduler: TestScheduler())
    let characteristic = FakeCharacteristic(uuidString: MightierBLEConstants.midiCharacteristicUUID, properties: [.notify])
    let service = FakeService(uuidString: MightierBLEConstants.midiServiceUUID, characteristics: [characteristic])
    let peripheral = FakePeripheral(id: UUID(), name: "NUX MIGHTY AIR", services: [service])

    manager.startScan(timeout: 5)
    central.emitDiscovery(peripheral: peripheral, advertisementName: nil, rssi: -45)
    manager.connect(to: peripheral.identifier, timeout: 5)
    central.emitConnected(peripheral)
    peripheral.emitServicesDiscovered()
    peripheral.emitCharacteristicsDiscovered(for: service)

    #expect(central.cancelledPeripheralIDs == [peripheral.identifier])
    #expect(peripheral.notifiedCharacteristicUUIDs.isEmpty)
    #expect(manager.lastError == .midiCharacteristicMissingWriteSupport(peripheral.identifier))
}
