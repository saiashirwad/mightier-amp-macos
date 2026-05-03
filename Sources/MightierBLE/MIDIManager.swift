import Foundation
import MightierCore

public enum MIDIManagerError: Error, Equatable, Sendable {
    case characteristicDoesNotSupportWriteType(BLECharacteristicWriteType)
    case payloadExceedsMaximumLength(length: Int, maximum: Int, type: BLECharacteristicWriteType)
}

public final class MIDIManager {
    private let peripheral: PeripheralRepresenting
    private let characteristic: CharacteristicRepresenting
    private let queue: MIDIWriteQueue

    public init(
        peripheral: PeripheralRepresenting,
        characteristic: CharacteristicRepresenting,
        clock: MIDIWriteClock = SystemMIDIWriteClock(),
        scheduler: BLEScheduler = DispatchBLEScheduler()
    ) {
        self.peripheral = peripheral
        self.characteristic = characteristic
        self.queue = MIDIWriteQueue(clock: clock, scheduler: scheduler) { [weak peripheral, weak characteristic] operation in
            guard let peripheral, let characteristic else { return }
            try MIDIManager.write(operation, to: peripheral, characteristic: characteristic)
        }
    }

    public var pendingWriteCount: Int {
        queue.pendingCount
    }

    public var lastWriteError: Error? {
        queue.lastError
    }

    public var onWriteError: ((Error) -> Void)? {
        get { queue.onError }
        set { queue.onError = newValue }
    }

    public func send(_ message: CCMessage) {
        queue.enqueue(MIDIWriteOperation(message: message))
    }

    public func send(_ message: SysExMessage) {
        queue.enqueue(MIDIWriteOperation(message: message))
    }

    public func flushPendingWrites() {
        queue.flush()
    }

    public func cancelPendingWritesOnDisconnect() {
        queue.cancel()
    }

    public static func write(
        _ operation: MIDIWriteOperation,
        to peripheral: PeripheralRepresenting,
        characteristic: CharacteristicRepresenting
    ) throws {
        let writeType = selectedWriteType(for: operation.kind, characteristic: characteristic)
        try validate(characteristic: characteristic, supports: writeType)
        let maximumLength = peripheral.maximumWriteValueLength(for: writeType)
        let data = operation.data
        guard data.count <= maximumLength else {
            throw MIDIManagerError.payloadExceedsMaximumLength(length: data.count, maximum: maximumLength, type: writeType)
        }
        peripheral.writeValue(data, for: characteristic, type: writeType)
    }

    public static func selectedWriteType(
        for kind: MIDIWriteKind,
        characteristic: CharacteristicRepresenting
    ) -> BLECharacteristicWriteType {
        switch kind {
        case .criticalSysEx:
            .withResponse
        case .realtimeControlChange:
            characteristic.properties.contains(.writeWithoutResponse) ? .withoutResponse : .withResponse
        }
    }

    private static func validate(
        characteristic: CharacteristicRepresenting,
        supports writeType: BLECharacteristicWriteType
    ) throws {
        switch writeType {
        case .withResponse:
            guard characteristic.properties.contains(.write) else {
                throw MIDIManagerError.characteristicDoesNotSupportWriteType(writeType)
            }
        case .withoutResponse:
            guard characteristic.properties.contains(.writeWithoutResponse) else {
                throw MIDIManagerError.characteristicDoesNotSupportWriteType(writeType)
            }
        }
    }
}
