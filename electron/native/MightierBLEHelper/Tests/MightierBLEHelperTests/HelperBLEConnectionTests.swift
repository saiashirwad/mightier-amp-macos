import Foundation
import Testing
@testable import MightierBLEHelper

@Test func scanStartUsesMIDIServiceFilterAndScanStopReturnsPoweredOn() {
    let central = FakeCentral(state: .poweredOn)
    let scheduler = TestScheduler()
    let manager = BLEManager(central: central, scheduler: scheduler)

    manager.startScan(timeout: 5, allowDuplicates: false)

    #expect(central.scanRequests == [
        FakeCentral.ScanRequest(serviceUUIDs: [MightierBLEConstants.midiServiceUUID], allowDuplicates: false)
    ])
    #expect(manager.state == .scanning(message: "Scanning for Mighty MIDI devices...", devices: []))

    manager.stopScan()

    #expect(central.stopScanCount == 1)
    #expect(manager.state == .poweredOn(message: "Scan stopped."))
    scheduler.runNext()
    #expect(manager.lastError == nil)
}

@Test func scanTimeoutWithNoDevicesStopsScanAndReportsNoDevices() {
    let central = FakeCentral(state: .poweredOn)
    let scheduler = TestScheduler()
    let manager = BLEManager(central: central, scheduler: scheduler)

    manager.startScan(timeout: 3)
    scheduler.runNext()

    #expect(central.stopScanCount == 1)
    #expect(manager.scanResults.isEmpty)
    #expect(manager.lastError == .scanTimedOut)
    #expect(manager.state == .disconnected(message: BLEManagerError.scanTimedOut.message))
}

@Test func duplicateDeviceAdvertisementsAreFilteredAndUpdated() throws {
    let central = FakeCentral(state: .poweredOn)
    let manager = BLEManager(central: central, scheduler: TestScheduler())
    let peripheral = FakePeripheral(id: UUID(), name: "NUX MIGHTY AIR")

    manager.startScan(timeout: 5)
    central.emitDiscovery(peripheral: peripheral, advertisementName: "Mighty Air", rssi: -71)
    central.emitDiscovery(peripheral: peripheral, advertisementName: "Mighty Air", rssi: -42)

    let result = try #require(manager.scanResults.first)
    #expect(manager.scanResults.count == 1)
    #expect(result.id == peripheral.identifier)
    #expect(result.name == "Mighty Air")
    #expect(result.rssi == -42)
    #expect(manager.state == .scanning(message: "Found 1 Mighty MIDI device(s).", devices: manager.scanResults))
}

@Test func connectSuccessDiscoversServiceCharacteristicAndEntersConnectedState() throws {
    let central = FakeCentral(state: .poweredOn)
    let manager = BLEManager(central: central, scheduler: TestScheduler())
    let characteristic = FakeCharacteristic(
        uuidString: MightierBLEConstants.midiCharacteristicUUID,
        properties: [.notify, .write, .writeWithoutResponse]
    )
    let service = FakeService(uuidString: MightierBLEConstants.midiServiceUUID, characteristics: [characteristic])
    let peripheral = FakePeripheral(id: UUID(), name: "NUX MIGHTY AIR", services: [service])

    manager.startScan(timeout: 5)
    central.emitDiscovery(peripheral: peripheral, advertisementName: nil, rssi: -45)
    manager.connect(to: peripheral.identifier, timeout: 5)
    central.emitConnected(peripheral)
    peripheral.emitServicesDiscovered()
    peripheral.emitCharacteristicsDiscovered(for: service)
    characteristic.isNotifying = true
    peripheral.emitNotificationUpdated(for: characteristic)

    let device = try #require(manager.scanResults.first)
    #expect(central.stopScanCount == 1)
    #expect(central.connectedPeripheralIDs == [peripheral.identifier])
    #expect(peripheral.discoveredServiceUUIDs == [MightierBLEConstants.midiServiceUUID])
    #expect(peripheral.discoveredCharacteristicUUIDs == [MightierBLEConstants.midiCharacteristicUUID])
    #expect(peripheral.notifiedCharacteristicUUIDs == [MightierBLEConstants.midiCharacteristicUUID])
    #expect(manager.state == .connected(message: "Connected to NUX MIGHTY AIR.", device: device))
    #expect(manager.lastError == nil)
}

@Test func disconnectDuringWriteCancelsQueuedOperationsAndReportsDisconnect() throws {
    let central = FakeCentral(state: .poweredOn)
    let clock = TestMIDIWriteClock()
    let scheduler = TestScheduler(clock: clock)
    let manager = BLEManager(central: central, scheduler: scheduler, midiClock: clock)
    let characteristic = FakeCharacteristic(
        uuidString: MightierBLEConstants.midiCharacteristicUUID,
        properties: [.notify, .writeWithoutResponse]
    )
    let service = FakeService(uuidString: MightierBLEConstants.midiServiceUUID, characteristics: [characteristic])
    let peripheral = FakePeripheral(id: UUID(), name: "NUX MIGHTY AIR", services: [service])

    connect(manager: manager, central: central, peripheral: peripheral, service: service, characteristic: characteristic)
    _ = manager.send(parameter: ParameterCommitPayload(slot: 0, parameter: "12", value: 0.5))
    _ = manager.send(parameter: ParameterCommitPayload(slot: 0, parameter: "13", value: 0.5))
    central.emitDisconnected(peripheral, error: TestError("link lost"))
    scheduler.runNext()

    #expect(peripheral.writes.count == 1)
    #expect(manager.lastError == .disconnected(peripheral.identifier, "link lost"))
    #expect(manager.state == .disconnected(message: BLEManagerError.disconnected(peripheral.identifier, "link lost").message))
}

@Test func helperShutdownDisconnectsAndRejectsSubsequentCommands() {
    let central = FakeCentral(state: .poweredOn)
    let manager = BLEManager(central: central, scheduler: TestScheduler())
    let transport = RecordingTransport()
    let runtime = HelperRuntime(manager: manager, transport: transport)
    let shutdown = commandRequest(id: "shutdown-1", payload: .helperShutdown(HelperShutdownPayload(reason: "test shutdown", gracePeriodMs: 100)))
    let scan = commandRequest(id: "scan-after-shutdown", payload: .scanStart(ScanStartPayload(allowDuplicates: nil, scanTimeoutMs: nil)))

    runtime.handle(shutdown)
    runtime.handle(scan)

    #expect(runtime.isShuttingDown)
    #expect(manager.state == .disconnected(message: "Helper shutting down."))
    #expect(central.stopScanCount == 1)
    #expect(response(id: "shutdown-1", in: transport.messages)?.ok == true)
    let rejected = response(id: "scan-after-shutdown", in: transport.messages)
    #expect(rejected?.ok == false)
    #expect(rejected?.error?.code == .helperShuttingDown)
    #expect(transport.diagnostics.isEmpty)
}
