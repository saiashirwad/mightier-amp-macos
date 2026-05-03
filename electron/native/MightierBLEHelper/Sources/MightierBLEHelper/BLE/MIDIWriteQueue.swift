import Foundation
import MightierCore

protocol MIDIWriteClock: AnyObject {
    var now: TimeInterval { get }
}

final class SystemMIDIWriteClock: MIDIWriteClock {
    var now: TimeInterval {
        Date().timeIntervalSinceReferenceDate
    }
}

enum MIDIWriteKind: Equatable, Sendable {
    case realtimeControlChange
    case criticalSysEx
}

struct MIDIWriteOperation: Equatable, Sendable {
    let packet: BLEMIDIPacket
    let kind: MIDIWriteKind

    var data: Data {
        Data(packet.bytes)
    }

    init(packet: BLEMIDIPacket, kind: MIDIWriteKind) {
        self.packet = packet
        self.kind = kind
    }

    init(message: CCMessage) {
        self.init(packet: BLEMIDIPacket(message), kind: .realtimeControlChange)
    }

    init(message: SysExMessage) {
        self.init(packet: BLEMIDIPacket(message), kind: .criticalSysEx)
    }
}

enum MIDIWriteQueueError: Error, Equatable, Sendable {
    case cancelled
    case full(capacity: Int)
}

final class MIDIWriteQueue {
    let minimumDelay: TimeInterval
    let capacity: Int
    var onError: ((Error) -> Void)?

    var pendingCount: Int {
        lock.withLock { pending.count }
    }

    var lastError: Error? {
        lock.withLock { storedLastError }
    }

    private let clock: MIDIWriteClock
    private let scheduler: BLEScheduler
    private let writer: (MIDIWriteOperation) throws -> Void
    private let lock = NSRecursiveLock()
    private var pending: [MIDIWriteOperation] = []
    private var scheduledTask: BLEScheduledTask?
    private var lastWriteTime: TimeInterval?
    private var isCancelled = false
    private var storedLastError: Error?

    init(
        minimumDelay: TimeInterval = 0.010,
        capacity: Int = 128,
        clock: MIDIWriteClock = SystemMIDIWriteClock(),
        scheduler: BLEScheduler = DispatchBLEScheduler(),
        writer: @escaping (MIDIWriteOperation) throws -> Void
    ) {
        self.minimumDelay = minimumDelay
        self.capacity = capacity
        self.clock = clock
        self.scheduler = scheduler
        self.writer = writer
    }

    @discardableResult
    func enqueue(_ operation: MIDIWriteOperation) -> Bool {
        let accepted = lock.withLock { () -> Bool in
            guard pending.count < capacity else { return false }
            isCancelled = false
            pending.append(operation)
            return true
        }
        if accepted {
            processNextIfPossible()
        } else {
            recordError(MIDIWriteQueueError.full(capacity: capacity))
        }
        return accepted
    }

    func flush() {
        lock.withLock {
            scheduledTask?.cancel()
            scheduledTask = nil
            pending.removeAll()
        }
    }

    func cancel() {
        lock.withLock {
            scheduledTask?.cancel()
            scheduledTask = nil
            pending.removeAll()
            isCancelled = true
        }
        recordError(MIDIWriteQueueError.cancelled)
    }

    private func processNextIfPossible() {
        let action: (() -> Void)? = lock.withLock {
            guard scheduledTask == nil, !pending.isEmpty, !isCancelled else { return nil }
            if let lastWriteTime {
                let delay = minimumDelay - (clock.now - lastWriteTime)
                if delay > 0 {
                    scheduledTask = scheduler.schedule(after: delay) { [weak self] in
                        self?.handleScheduledWrite()
                    }
                    return nil
                }
            }
            return { [weak self] in self?.writeNext() }
        }
        action?()
    }

    private func handleScheduledWrite() {
        let shouldWrite = lock.withLock {
            scheduledTask = nil
            return !pending.isEmpty && !isCancelled
        }
        if shouldWrite { writeNext() }
    }

    private func writeNext() {
        let operation = lock.withLock { pending.isEmpty || isCancelled ? nil : pending.removeFirst() }
        guard let operation else { return }
        do {
            try writer(operation)
            lock.withLock { lastWriteTime = clock.now }
        } catch {
            recordError(error)
        }
        processNextIfPossible()
    }

    private func recordError(_ error: Error) {
        lock.withLock { storedLastError = error }
        onError?(error)
    }
}

enum MIDIManagerError: Error, Equatable, Sendable {
    case characteristicDoesNotSupportWriteType(BLECharacteristicWriteType)
    case payloadExceedsMaximumLength(length: Int, maximum: Int, type: BLECharacteristicWriteType)
}

final class MIDIManager {
    private let queue: MIDIWriteQueue

    var pendingWriteCount: Int { queue.pendingCount }
    var lastWriteError: Error? { queue.lastError }
    var onWriteError: ((Error) -> Void)? {
        get { queue.onError }
        set { queue.onError = newValue }
    }

    init(
        peripheral: PeripheralRepresenting,
        characteristic: CharacteristicRepresenting,
        clock: MIDIWriteClock = SystemMIDIWriteClock(),
        scheduler: BLEScheduler = DispatchBLEScheduler(),
        queueCapacity: Int = 128
    ) {
        self.queue = MIDIWriteQueue(capacity: queueCapacity, clock: clock, scheduler: scheduler) { [weak peripheral, weak characteristic] operation in
            guard let peripheral, let characteristic else { return }
            try MIDIManager.write(operation, to: peripheral, characteristic: characteristic)
        }
    }

    @discardableResult
    func send(_ message: CCMessage) -> Bool {
        queue.enqueue(MIDIWriteOperation(message: message))
    }

    @discardableResult
    func send(_ message: SysExMessage) -> Bool {
        queue.enqueue(MIDIWriteOperation(message: message))
    }

    @discardableResult
    func send(_ operation: MIDIWriteOperation) -> Bool {
        queue.enqueue(operation)
    }

    func cancelPendingWritesOnDisconnect() {
        queue.cancel()
    }

    static func write(_ operation: MIDIWriteOperation, to peripheral: PeripheralRepresenting, characteristic: CharacteristicRepresenting) throws {
        let writeType = selectedWriteType(for: operation.kind, characteristic: characteristic)
        try validate(characteristic: characteristic, supports: writeType)
        let maximumLength = peripheral.maximumWriteValueLength(for: writeType)
        let data = operation.data
        guard data.count <= maximumLength else {
            throw MIDIManagerError.payloadExceedsMaximumLength(length: data.count, maximum: maximumLength, type: writeType)
        }
        peripheral.writeValue(data, for: characteristic, type: writeType)
    }

    static func selectedWriteType(for kind: MIDIWriteKind, characteristic: CharacteristicRepresenting) -> BLECharacteristicWriteType {
        switch kind {
        case .criticalSysEx: .withResponse
        case .realtimeControlChange: characteristic.properties.contains(.writeWithoutResponse) ? .withoutResponse : .withResponse
        }
    }

    private static func validate(characteristic: CharacteristicRepresenting, supports writeType: BLECharacteristicWriteType) throws {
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

private extension NSRecursiveLock {
    func withLock<T>(_ action: () throws -> T) rethrows -> T {
        lock()
        defer { unlock() }
        return try action()
    }
}
