import Foundation
import MightierCore
import Testing
@testable import MightierBLEHelper

@Test func midiWriteQueueSpacesWritesByTenMilliseconds() throws {
    let clock = TestMIDIWriteClock()
    let scheduler = TestScheduler(clock: clock)
    var writes: [(bytes: [UInt8], time: TimeInterval)] = []
    let queue = MIDIWriteQueue(clock: clock, scheduler: scheduler) { operation in
        writes.append((operation.packet.bytes, clock.now))
    }

    #expect(queue.enqueue(try MIDIWriteOperation(message: CCMessage(controlNumber: 12, value: 34))))
    #expect(queue.enqueue(try MIDIWriteOperation(message: CCMessage(controlNumber: 13, value: 35))))

    #expect(writes.map(\.bytes) == [[0x80, 0x80, 0xB0, 12, 34]])
    #expect(scheduler.scheduledIntervals == [0.010])

    scheduler.runNext()

    #expect(writes.map(\.bytes) == [[0x80, 0x80, 0xB0, 12, 34], [0x80, 0x80, 0xB0, 13, 35]])
    #expect(writes[1].time - writes[0].time >= 0.010)
}

@Test func midiWriteQueueReportsSaturationWithoutDroppingAcceptedWrites() throws {
    let clock = TestMIDIWriteClock()
    let scheduler = TestScheduler(clock: clock)
    var writeCount = 0
    var errors: [MIDIWriteQueueError] = []
    let queue = MIDIWriteQueue(capacity: 1, clock: clock, scheduler: scheduler) { _ in
        writeCount += 1
    }
    queue.onError = { error in
        if let error = error as? MIDIWriteQueueError {
            errors.append(error)
        }
    }

    #expect(queue.enqueue(try MIDIWriteOperation(message: CCMessage(controlNumber: 12, value: 34))))
    #expect(queue.enqueue(try MIDIWriteOperation(message: CCMessage(controlNumber: 13, value: 35))))
    #expect(!queue.enqueue(try MIDIWriteOperation(message: CCMessage(controlNumber: 14, value: 36))))
    scheduler.runNext()

    #expect(writeCount == 2)
    #expect(queue.pendingCount == 0)
    #expect(errors == [.full(capacity: 1)])
    #expect(queue.lastError as? MIDIWriteQueueError == .full(capacity: 1))
}

@Test func managerMapsWriteQueueSaturationToProtocolError() throws {
    let central = FakeCentral(state: .poweredOn)
    let clock = TestMIDIWriteClock()
    let scheduler = TestScheduler(clock: clock)
    let manager = BLEManager(central: central, scheduler: scheduler, midiClock: clock, queueCapacity: 4)
    let characteristic = FakeCharacteristic(
        uuidString: MightierBLEConstants.midiCharacteristicUUID,
        properties: [.notify, .write, .writeWithoutResponse]
    )
    let service = FakeService(uuidString: MightierBLEConstants.midiServiceUUID, characteristics: [characteristic])
    let peripheral = FakePeripheral(id: UUID(), name: "NUX MIGHTY AIR", services: [service])

    connect(manager: manager, central: central, peripheral: peripheral, service: service, characteristic: characteristic)
    #expect(manager.send(parameter: ParameterCommitPayload(slot: 0, parameter: "12", value: 0.4)))
    let accepted = manager.send(parameter: ParameterCommitPayload(slot: 0, parameter: "13", value: 0.4))

    #expect(!accepted)
    #expect(manager.lastError == .midiQueueFull(4))
    #expect(manager.lastError?.protocolError.code == .midiQueueFull)
}
