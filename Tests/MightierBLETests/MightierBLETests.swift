import Foundation
import Testing
@testable import MightierCore
@testable import MightierBLE

@Test func moduleName() {
    #expect(MightierBLEModule.name == "MightierBLE")
    #expect(MightierBLEModule.coreModuleName == "MightierCore")
}

@Test func centralStateTransitionsMapToUIStates() {
    let central = FakeCentral(state: .unsupported)
    let manager = BLEManager(central: central, scheduler: TestScheduler())

    #expect(manager.state == .unsupported(message: "Bluetooth LE is not supported on this Mac."))

    central.state = .unauthorized
    central.delegate?.centralManagerDidUpdateState(central)
    #expect(manager.state == .unauthorized(message: "Bluetooth permission is required to connect to the amplifier."))

    central.state = .poweredOff
    central.delegate?.centralManagerDidUpdateState(central)
    #expect(manager.state == .poweredOff(message: "Bluetooth is powered off."))

    central.state = .resetting
    central.delegate?.centralManagerDidUpdateState(central)
    #expect(manager.state == .resetting(message: "Bluetooth is resetting."))

    central.state = .poweredOn
    central.delegate?.centralManagerDidUpdateState(central)
    #expect(manager.state == .poweredOn(message: "Bluetooth is powered on."))
}

@Test func scanStartsOnlyWhenPoweredOnAndUsesMIDIServiceFilter() {
    let central = FakeCentral(state: .poweredOff)
    let manager = BLEManager(central: central, scheduler: TestScheduler())

    manager.startScan(timeout: 1)

    #expect(central.scanRequests.isEmpty)
    #expect(manager.lastError == .scanRequiresPoweredOn)

    central.state = .poweredOn
    central.delegate?.centralManagerDidUpdateState(central)
    manager.startScan(timeout: 1)

    #expect(central.scanRequests.count == 1)
    #expect(central.scanRequests.first?.serviceUUIDs == [MightierBLEConstants.midiServiceUUID])
    #expect(central.scanRequests.first?.allowDuplicates == true)
}

@Test func scanTimeoutWithoutDevicesStopsScanAndReportsError() {
    let central = FakeCentral(state: .poweredOn)
    let scheduler = TestScheduler()
    let manager = BLEManager(central: central, scheduler: scheduler)

    manager.startScan(timeout: 3)
    scheduler.runNext()

    #expect(central.stopScanCount == 1)
    #expect(manager.lastError == .scanTimedOut)
    #expect(manager.state == .disconnected(message: BLEManagerError.scanTimedOut.message))
}

@Test func duplicateAdvertisementsMergeAndUpdateRSSI() throws {
    let central = FakeCentral(state: .poweredOn)
    let manager = BLEManager(central: central, scheduler: TestScheduler())
    let peripheral = FakePeripheral(id: UUID(), name: "NUX MIGHTY AIR")

    manager.startScan(timeout: 5)
    central.emitDiscovery(peripheral: peripheral, advertisementName: "Mighty Air", rssi: -72)
    central.emitDiscovery(peripheral: peripheral, advertisementName: "Mighty Air", rssi: -48)

    let result = try #require(manager.scanResults.first)
    #expect(manager.scanResults.count == 1)
    #expect(result.name == "Mighty Air")
    #expect(result.id == peripheral.identifier)
    #expect(result.rssi == -48)
    #expect(manager.state == .scanning(message: "Found 1 Mighty MIDI device(s).", devices: manager.scanResults))
}

@Test func connectionTimeoutCancelsPeripheralAndReturnsDisconnected() {
    let central = FakeCentral(state: .poweredOn)
    let scheduler = TestScheduler()
    let manager = BLEManager(central: central, scheduler: scheduler)
    let peripheral = FakePeripheral(id: UUID(), name: "NUX MIGHTY AIR")

    manager.startScan(timeout: 5)
    central.emitDiscovery(peripheral: peripheral, advertisementName: nil, rssi: -50)
    manager.connect(to: peripheral.identifier, timeout: 2)
    scheduler.runNext()

    #expect(central.cancelledPeripheralIDs == [peripheral.identifier])
    #expect(manager.lastError == .connectionTimedOut(peripheral.identifier))
    #expect(manager.state == .disconnected(message: BLEManagerError.connectionTimedOut(peripheral.identifier).message))
}

@Test func successfulConnectionDiscoversMIDICharacteristicAndEnablesNotifications() throws {
    let central = FakeCentral(state: .poweredOn)
    let manager = BLEManager(central: central, scheduler: TestScheduler())
    let characteristic = FakeCharacteristic(
        uuidString: MightierBLEConstants.midiCharacteristicUUID,
        properties: [.notify, .writeWithoutResponse]
    )
    let service = FakeService(uuidString: MightierBLEConstants.midiServiceUUID, characteristics: [characteristic])
    let peripheral = FakePeripheral(id: UUID(), name: "NUX MIGHTY AIR", services: [service])

    manager.startScan(timeout: 5)
    central.emitDiscovery(peripheral: peripheral, advertisementName: nil, rssi: -45)
    manager.connect(to: peripheral.identifier, timeout: 5)
    central.emitConnected(peripheral)
    peripheral.emitServicesDiscovered()
    peripheral.emitCharacteristicsDiscovered(for: service)

    #expect(peripheral.discoveredServiceUUIDs == [MightierBLEConstants.midiServiceUUID])
    #expect(peripheral.discoveredCharacteristicUUIDs == [MightierBLEConstants.midiCharacteristicUUID])
    #expect(peripheral.notifiedCharacteristicUUIDs == [MightierBLEConstants.midiCharacteristicUUID])
    #expect(manager.state == .discovering(message: "Enabling Mighty MIDI notifications...", device: manager.scanResults[0]))

    characteristic.isNotifying = true
    peripheral.emitNotificationUpdated(for: characteristic)

    let device = try #require(manager.scanResults.first)
    #expect(manager.state == .connected(message: "Connected to NUX MIGHTY AIR.", device: device))
    #expect(manager.lastError == nil)
}

@Test func disconnectDuringServiceDiscoveryIsRecoverable() {
    let central = FakeCentral(state: .poweredOn)
    let manager = BLEManager(central: central, scheduler: TestScheduler())
    let peripheral = FakePeripheral(id: UUID(), name: "NUX MIGHTY AIR")

    manager.startScan(timeout: 5)
    central.emitDiscovery(peripheral: peripheral, advertisementName: nil, rssi: -45)
    manager.connect(to: peripheral.identifier, timeout: 5)
    central.emitConnected(peripheral)
    central.emitDisconnected(peripheral, error: TestError("link lost"))

    #expect(manager.lastError == .disconnected(peripheral.identifier, "link lost"))
    #expect(manager.state == .disconnected(message: BLEManagerError.disconnected(peripheral.identifier, "link lost").message))
}

@Test func missingMIDIServiceDisconnectsGracefully() {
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
}

@Test func missingMIDICharacteristicDisconnectsGracefully() {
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
}

@Test func midiCharacteristicMustSupportWrites() {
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
    #expect(manager.lastError == .midiCharacteristicMissingWriteSupport(peripheral.identifier))
    #expect(peripheral.notifiedCharacteristicUUIDs.isEmpty)
}

@Test func notificationEnablementFailureDisconnectsGracefully() {
    let central = FakeCentral(state: .poweredOn)
    let manager = BLEManager(central: central, scheduler: TestScheduler())
    let characteristic = FakeCharacteristic(
        uuidString: MightierBLEConstants.midiCharacteristicUUID,
        properties: [.notify, .writeWithoutResponse]
    )
    let service = FakeService(uuidString: MightierBLEConstants.midiServiceUUID, characteristics: [characteristic])
    let peripheral = FakePeripheral(id: UUID(), name: "NUX MIGHTY AIR", services: [service])

    manager.startScan(timeout: 5)
    central.emitDiscovery(peripheral: peripheral, advertisementName: nil, rssi: -45)
    manager.connect(to: peripheral.identifier, timeout: 5)
    central.emitConnected(peripheral)
    peripheral.emitServicesDiscovered()
    peripheral.emitCharacteristicsDiscovered(for: service)
    peripheral.emitNotificationUpdated(for: characteristic, error: TestError("notify failed"))

    #expect(central.cancelledPeripheralIDs == [peripheral.identifier])
    #expect(manager.lastError == .notificationEnablementFailed(peripheral.identifier))
}

@Test func scanWhileConnectedIsRejectedAndKeepsDisconnectHandle() throws {
    let central = FakeCentral(state: .poweredOn)
    let manager = BLEManager(central: central, scheduler: TestScheduler())
    let characteristic = FakeCharacteristic(
        uuidString: MightierBLEConstants.midiCharacteristicUUID,
        properties: [.notify, .writeWithoutResponse]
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

    let connectedState = manager.state
    manager.startScan(timeout: 5)

    #expect(manager.lastError == .scanRequiresPoweredOn)
    #expect(manager.state == connectedState)
    manager.disconnect()
    #expect(central.cancelledPeripheralIDs == [peripheral.identifier])
}

@Test func reconnectAfterDisconnectUsesPreviousScanResult() throws {
    let central = FakeCentral(state: .poweredOn)
    let manager = BLEManager(central: central, scheduler: TestScheduler())
    let characteristic = FakeCharacteristic(
        uuidString: MightierBLEConstants.midiCharacteristicUUID,
        properties: [.notify, .writeWithoutResponse]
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
    central.emitDisconnected(peripheral, error: nil)

    manager.connect(to: peripheral.identifier, timeout: 5)
    central.emitConnected(peripheral)
    peripheral.emitServicesDiscovered()
    peripheral.emitCharacteristicsDiscovered(for: service)
    peripheral.emitNotificationUpdated(for: characteristic)

    let device = try #require(manager.scanResults.first)
    #expect(central.connectedPeripheralIDs == [peripheral.identifier, peripheral.identifier])
    #expect(manager.state == .connected(message: "Connected to NUX MIGHTY AIR.", device: device))
}

@Test func midiWriteQueueEnforcesMinimumDelayBetweenWrites() throws {
    let clock = TestMIDIWriteClock()
    let scheduler = TestScheduler(clock: clock)
    var writes: [(bytes: [UInt8], time: TimeInterval)] = []
    let queue = MIDIWriteQueue(clock: clock, scheduler: scheduler) { operation in
        writes.append((operation.packet.bytes, clock.now))
    }

    queue.enqueue(try MIDIWriteOperation(message: CCMessage(controlNumber: 12, value: 34)))
    queue.enqueue(try MIDIWriteOperation(message: CCMessage(controlNumber: 13, value: 35)))

    #expect(writes.map(\.bytes) == [[0x80, 0x80, 0xB0, 12, 34]])
    #expect(scheduler.scheduledIntervals == [0.010])

    scheduler.runNext()

    #expect(writes.map(\.bytes) == [[0x80, 0x80, 0xB0, 12, 34], [0x80, 0x80, 0xB0, 13, 35]])
    #expect(writes[1].time - writes[0].time >= 0.010)
}

@Test func midiWriteQueueCancelFlushesPendingWritesOnDisconnect() throws {
    let clock = TestMIDIWriteClock()
    let scheduler = TestScheduler(clock: clock)
    var writes: [[UInt8]] = []
    let queue = MIDIWriteQueue(clock: clock, scheduler: scheduler) { operation in
        writes.append(operation.packet.bytes)
    }

    queue.enqueue(try MIDIWriteOperation(message: CCMessage(controlNumber: 12, value: 34)))
    queue.enqueue(try MIDIWriteOperation(message: CCMessage(controlNumber: 13, value: 35)))
    queue.cancel()
    scheduler.runNext()

    #expect(writes == [[0x80, 0x80, 0xB0, 12, 34]])
    #expect(queue.pendingCount == 0)
    #expect(queue.lastError as? MIDIWriteQueueError == .cancelled)
}

@Test func midiManagerSelectsWriteTypesByMessageCriticalityAndCharacteristicSupport() throws {
    let peripheral = FakePeripheral(id: UUID(), name: "NUX MIGHTY AIR")
    let realtimeCharacteristic = FakeCharacteristic(
        uuidString: MightierBLEConstants.midiCharacteristicUUID,
        properties: [.write, .writeWithoutResponse]
    )
    let responseOnlyCharacteristic = FakeCharacteristic(
        uuidString: MightierBLEConstants.midiCharacteristicUUID,
        properties: [.write]
    )
    let cc = MIDIWriteOperation(message: try CCMessage(controlNumber: 12, value: 34))
    let sysEx = MIDIWriteOperation(message: try SysExMessage(deviceMessageID: Int(DeviceMessageID.systemControl), payloadByte: 1))

    try MIDIManager.write(cc, to: peripheral, characteristic: realtimeCharacteristic)
    try MIDIManager.write(sysEx, to: peripheral, characteristic: realtimeCharacteristic)
    try MIDIManager.write(cc, to: peripheral, characteristic: responseOnlyCharacteristic)

    #expect(peripheral.writes.map(\.type) == [.withoutResponse, .withResponse, .withResponse])
    #expect(peripheral.writes[0].bytes == [0x80, 0x80, 0xB0, 12, 34])
}

@Test func midiManagerRejectsUnsupportedWriteTypesInsteadOfWriting() throws {
    let peripheral = FakePeripheral(id: UUID(), name: "NUX MIGHTY AIR")
    let withoutResponseOnlyCharacteristic = FakeCharacteristic(
        uuidString: MightierBLEConstants.midiCharacteristicUUID,
        properties: [.writeWithoutResponse]
    )
    let sysEx = MIDIWriteOperation(message: try SysExMessage(deviceMessageID: Int(DeviceMessageID.systemControl), payloadByte: 1))

    #expect(throws: MIDIManagerError.characteristicDoesNotSupportWriteType(.withResponse)) {
        try MIDIManager.write(sysEx, to: peripheral, characteristic: withoutResponseOnlyCharacteristic)
    }
    #expect(peripheral.writes.isEmpty)
}

@Test func midiManagerRejectsPayloadsLongerThanPeripheralMaximum() throws {
    let peripheral = FakePeripheral(id: UUID(), name: "NUX MIGHTY AIR")
    peripheral.maximumWriteLengths[.withResponse] = 12
    let characteristic = FakeCharacteristic(
        uuidString: MightierBLEConstants.midiCharacteristicUUID,
        properties: [.write]
    )
    let sysEx = MIDIWriteOperation(message: try SysExMessage(deviceMessageID: Int(DeviceMessageID.systemControl), payload: [1, 2, 3]))

    #expect(throws: MIDIManagerError.payloadExceedsMaximumLength(length: 15, maximum: 12, type: .withResponse)) {
        try MIDIManager.write(sysEx, to: peripheral, characteristic: characteristic)
    }
    #expect(peripheral.writes.isEmpty)
}

@Test func midiManagerDisconnectCancellationFlushesQueuedOperations() throws {
    let clock = TestMIDIWriteClock()
    let scheduler = TestScheduler(clock: clock)
    let peripheral = FakePeripheral(id: UUID(), name: "NUX MIGHTY AIR")
    let characteristic = FakeCharacteristic(
        uuidString: MightierBLEConstants.midiCharacteristicUUID,
        properties: [.write, .writeWithoutResponse]
    )
    let manager = MIDIManager(peripheral: peripheral, characteristic: characteristic, clock: clock, scheduler: scheduler)

    manager.send(try CCMessage(controlNumber: 12, value: 34))
    manager.send(try CCMessage(controlNumber: 13, value: 35))
    manager.cancelPendingWritesOnDisconnect()
    scheduler.runNext()

    #expect(peripheral.writes.map(\.bytes) == [[0x80, 0x80, 0xB0, 12, 34]])
    #expect(manager.pendingWriteCount == 0)
    #expect(manager.lastWriteError as? MIDIWriteQueueError == .cancelled)
}

@Test func incomingMIDIParserClassifiesFirmwareAndPresetPackets() throws {
    let firmware: [UInt8] = [0x80, 0x80, 0xF0, 0, 17, 34, 48, 0, 16, 21, 0x80, 0xF7]
    let presetPayload = Array(UInt8(1)...UInt8(12))
    let preset: [UInt8] = [0x80, 0x80, 0xF0, DeviceMessageID.getPreset, 2, 0x20] + presetPayload + [0x80, 0xF7]
    let expectedPresetChunk = try IncomingPresetChunk(presetIndex: 2, current: 0, total: 2, payload: presetPayload)

    #expect(IncomingMIDIMessageParser.parse(firmware) == .firmwareResponse(firmware))
    #expect(IncomingMIDIMessageParser.parse(preset) == .presetChunk(expectedPresetChunk))
    #expect(IncomingMIDIMessageParser.parse([0x80, 0x80, 0xB0, 12, 34]) == nil)
}

@Test func presetChunkAssemblerBuildsRawPayloadAtEntryPoint() throws {
    var assembler = PresetChunkAssembler()
    let firstPayload = Array(UInt8(1)...UInt8(12))
    let secondPayload = Array(UInt8(13)...UInt8(24))
    let first = try IncomingPresetChunk(presetIndex: 2, current: 0, total: 2, payload: firstPayload)
    let second = try IncomingPresetChunk(presetIndex: 2, current: 1, total: 2, payload: secondPayload)

    #expect(try assembler.append(first.assemblerInput) == nil)
    #expect(try assembler.append(second.assemblerInput) == firstPayload + secondPayload)
}

@Test func presetChunkAssemblerRejectsDuplicateAndOutOfOrderChunks() throws {
    var assembler = PresetChunkAssembler()
    let payload = Array(UInt8(1)...UInt8(12))
    let first = try IncomingPresetChunk(presetIndex: 2, current: 0, total: 3, payload: payload)
    let second = try IncomingPresetChunk(presetIndex: 2, current: 1, total: 3, payload: payload)
    let duplicate = try IncomingPresetChunk(presetIndex: 2, current: 1, total: 3, payload: payload)
    let outOfOrder = try IncomingPresetChunk(presetIndex: 2, current: 1, total: 3, payload: payload)

    #expect(try assembler.append(first.assemblerInput) == nil)
    #expect(try assembler.append(second.assemblerInput) == nil)
    #expect(throws: PresetProtocolError.duplicateChunk(1)) {
        _ = try assembler.append(duplicate.assemblerInput)
    }
    assembler.reset()
    #expect(throws: PresetProtocolError.outOfOrderChunk(expected: 0, received: 1)) {
        _ = try assembler.append(outOfOrder.assemblerInput)
    }
}

@Test func incomingPresetChunkRejectsInvalidNibbleAndPayloadInputs() {
    let payload = Array(repeating: UInt8(1), count: IncomingPresetChunk.payloadLength)

    #expect(throws: PresetProtocolError.invalidChunkHeader(0x00)) {
        _ = try IncomingPresetChunk(presetIndex: 0, current: 0, total: 0, payload: payload)
    }
    #expect(throws: PresetProtocolError.invalidChunkHeader(0xF0)) {
        _ = try IncomingPresetChunk(presetIndex: 0, current: 0, total: 16, payload: payload)
    }
    #expect(throws: PresetProtocolError.invalidChunkHeader(0x22)) {
        _ = try IncomingPresetChunk(presetIndex: 0, current: 2, total: 2, payload: payload)
    }
    #expect(throws: PresetProtocolError.invalidChunkLength(1)) {
        _ = try IncomingPresetChunk(presetIndex: 0, current: 0, total: 1, payload: [1])
    }
}

@Test func firmwareResponseParserReadsFlutterFirmwareByteIndex() throws {
    let response: [UInt8] = [0x80, 0x80, 0xF0, 0, 17, 34, 48, 0, 16, 21, 0x80, 0xF7]

    #expect(FirmwareResponseParser.firmwareByteIndex == 9)
    #expect(FirmwareResponseParser.parseFirmwareByte(from: response) == 21)
    #expect(FirmwareResponseParser.parseFirmwareVersion(from: response)?.description == "21.0.0")
}

@Test func firmwareResponseParserRejectsNonFirmwareResponses() {
    let wrongMarker: [UInt8] = [0x80, 0x80, 0xF0, 0, 17, 34, 48, 0, 5, 21, 0x80, 0xF7]
    let wrongVendor: [UInt8] = [0x80, 0x80, 0xF0, 0, 18, 34, 48, 0, 16, 21, 0x80, 0xF7]
    let missingTerminator: [UInt8] = [0x80, 0x80, 0xF0, 0, 17, 34, 48, 0, 16, 21, 0x80, 0]
    let tooShort: [UInt8] = [0x80, 0x80, 0xF0]

    #expect(FirmwareResponseParser.parseFirmwareByte(from: wrongMarker) == nil)
    #expect(FirmwareResponseParser.parseFirmwareByte(from: wrongVendor) == nil)
    #expect(FirmwareResponseParser.parseFirmwareByte(from: missingTerminator) == nil)
    #expect(FirmwareResponseParser.parseFirmwareByte(from: tooShort) == nil)
}

@Test func mightyAirCompatibleBLENamesAreIdentified() {
    #expect(DeviceDetectionService.isMightyAirCompatibleBLEName("NUX MIGHTY PLUG"))
    #expect(DeviceDetectionService.isMightyAirCompatibleBLEName("NUX MIGHTY AIR"))
    #expect(DeviceDetectionService.isMightyAirCompatibleBLEName("NUX NGA-10W"))
    #expect(DeviceDetectionService.isMightyAirCompatibleBLEName("nux mighty air"))
    #expect(!DeviceDetectionService.isMightyAirCompatibleBLEName("NUX OTHER AMP"))
}

@Test func abbreviatedBLENamesDoNotActivateMightyAirProfile() {
    for abbreviatedName in ["NUX", "MIGHTY", "AIR", "NUX MIGHTY"] {
        #expect(!DeviceDetectionService.isMightyAirCompatibleBLEName(abbreviatedName))
    }
}

@Test func mightyAirProductVendorIDsAreIdentified() {
    #expect(DeviceDetectionService.matchesMightyAirProductIDs(vendorID: 8721, productVID: 48))
    #expect(!DeviceDetectionService.matchesMightyAirProductIDs(vendorID: 8721, productVID: 49))
    #expect(!DeviceDetectionService.matchesMightyAirProductIDs(vendorID: nil, productVID: 48))
}

@Test func detectionActivatesMightyAirProfileByBLENameAfterFirmwareResponse() throws {
    let store = ConnectedDeviceProfileStore()
    let service = DeviceDetectionService(profileStore: store)
    let response = firmwareResponse(byte: 22)

    let profile = service.detect(bleName: "NUX MIGHTY AIR", firmwareResponse: response)

    #expect(profile.kind == .mightyAir)
    #expect(profile.displayName == "NUX MIGHTY AIR")
    #expect(profile.rawFirmwareByte == 22)
    #expect(profile.firmwareVersion?.description == "22.0.0")
    #expect(profile.identity == MightyAirProfile().identity)
    #expect(profile.supportsFullEditing)
    #expect(!profile.usesLimitedUIState)
    #expect(store.activeProfile == profile)
}

@Test func detectionActivatesMightyAirProfileByProductVendorIDsAfterFirmwareResponse() throws {
    let service = DeviceDetectionService()

    let profile = service.detect(
        bleName: "Stage Amp",
        vendorID: MightyAirProfile.vendorIDConstant,
        productVID: MightyAirProfile.productVIDConstant,
        firmwareResponse: firmwareResponse(byte: 21)
    )

    #expect(profile.kind == .mightyAir)
    #expect(profile.displayName == "Stage Amp")
    #expect(profile.identity?.vendorID == MightyAirProfile.vendorIDConstant)
    #expect(profile.identity?.productVID == MightyAirProfile.productVIDConstant)
}

@Test func unknownDeviceReturnsSafeLimitedUIStateAndStoresProfile() {
    let store = ConnectedDeviceProfileStore()
    let service = DeviceDetectionService(profileStore: store)

    let profile = service.detect(
        bleName: "Prototype MIDI Device",
        vendorID: 1,
        productVID: 2,
        firmwareResponse: firmwareResponse(byte: 19)
    )

    #expect(profile.kind == .unknownDevice)
    #expect(profile.displayName == "Prototype MIDI Device")
    #expect(profile.rawFirmwareByte == 19)
    #expect(profile.identity == nil)
    #expect(!profile.supportsFullEditing)
    #expect(profile.usesLimitedUIState)
    #expect(store.activeProfile == profile)
}

@Test func abbreviatedNameWithFirmwareResponseStillReturnsUnknownDevice() {
    let service = DeviceDetectionService()

    let profile = service.detect(bleName: "AIR", firmwareResponse: firmwareResponse(byte: 21))

    #expect(profile.kind == .unknownDevice)
    #expect(profile.displayName == "AIR")
    #expect(profile.usesLimitedUIState)
}

@Test func missingFirmwareResponseReturnsUnknownDeviceWithoutCrashing() {
    let service = DeviceDetectionService()

    let profile = service.detect(bleName: nil, vendorID: 8721, productVID: 48, firmwareResponse: [])

    #expect(profile.kind == .unknownDevice)
    #expect(profile.displayName == "Unknown Mighty Device")
    #expect(profile.rawFirmwareByte == nil)
    #expect(profile.usesLimitedUIState)
}

@Test func connectionFlowFollowsFlutterRequestOrder() throws {
    let service = DeviceDetectionService()
    let operations = try service.connectionOperations()
    let expectedBytes = [
        DeviceDetectionService.firmwareRequestBytes(),
        try SysExMessage(deviceMessageID: Int(DeviceMessageID.requestPreset), payloadByte: 0).bytes,
        try SysExMessage(deviceMessageID: Int(DeviceMessageID.requestManufacturer), payloadByte: 0).bytes,
        try SysExMessage(
            deviceMessageID: Int(DeviceMessageID.systemControl),
            payload: [DeviceDetectionService.usbAudioSystemCommand, 0, 0, 0, 0]
        ).bytes
    ]

    #expect(service.connectionSteps == [.requestFirmware, .requestPreset(index: 0), .requestManualSystemData, .requestUSBSettings])
    #expect(operations.map(\.kind) == [.criticalSysEx, .criticalSysEx, .criticalSysEx, .criticalSysEx])
    #expect(operations.map { $0.packet.bytes } == expectedBytes)
}

@Test func connectionFlowWritesFirmwareRequestThroughMIDIManagerPath() throws {
    let service = DeviceDetectionService()
    let peripheral = FakePeripheral(id: UUID(), name: "NUX MIGHTY AIR")
    let characteristic = FakeCharacteristic(uuidString: MightierBLEConstants.midiCharacteristicUUID, properties: [.write])

    try service.writeConnectionOperation(for: .requestFirmware, to: peripheral, characteristic: characteristic)

    #expect(peripheral.writes == [
        FakePeripheral.Write(
            bytes: DeviceDetectionService.firmwareRequestBytes(),
            characteristicUUID: MightierBLEConstants.midiCharacteristicUUID,
            type: .withResponse
        )
    ])
}

private func firmwareResponse(byte: UInt8) -> [UInt8] {
    [0x80, 0x80, 0xF0, 0, 17, 34, 48, 0, DeviceMessageID.project, byte, 0x80, 0xF7]
}

private final class FakeCentral: CentralManaging {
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

private final class FakePeripheral: PeripheralRepresenting {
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

private final class FakeService: ServiceRepresenting {
    let uuidString: String
    let characteristics: [CharacteristicRepresenting]

    init(uuidString: String, characteristics: [CharacteristicRepresenting]) {
        self.uuidString = uuidString
        self.characteristics = characteristics
    }
}

private final class FakeCharacteristic: CharacteristicRepresenting {
    let uuidString: String
    let properties: BLECharacteristicProperties
    var isNotifying = false

    init(uuidString: String, properties: BLECharacteristicProperties) {
        self.uuidString = uuidString
        self.properties = properties
    }
}

private final class TestScheduler: BLEScheduler {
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

private final class TestMIDIWriteClock: MIDIWriteClock {
    private(set) var now: TimeInterval = 0

    func advance(by interval: TimeInterval) {
        now += interval
    }
}

private final class TestScheduledTask: BLEScheduledTask {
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

private struct TestError: LocalizedError {
    let errorDescription: String?

    init(_ message: String) {
        self.errorDescription = message
    }
}
