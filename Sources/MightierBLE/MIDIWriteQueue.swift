import Foundation

public protocol MIDIWriteClock: AnyObject {
    var now: TimeInterval { get }
}

public final class SystemMIDIWriteClock: MIDIWriteClock {
    public init() {}

    public var now: TimeInterval {
        Date().timeIntervalSinceReferenceDate
    }
}

public enum MIDIWriteQueueError: Error, Equatable, Sendable {
    case cancelled
}

public final class MIDIWriteQueue {
    public let minimumDelay: TimeInterval
    public var pendingCount: Int {
        lock.withLock { pending.count }
    }

    public var lastError: Error? {
        lock.withLock { storedLastError }
    }

    public var onError: ((Error) -> Void)? {
        get { lock.withLock { storedOnError } }
        set { lock.withLock { storedOnError = newValue } }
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
    private var storedOnError: ((Error) -> Void)?

    public init(
        minimumDelay: TimeInterval = 0.010,
        clock: MIDIWriteClock = SystemMIDIWriteClock(),
        scheduler: BLEScheduler = DispatchBLEScheduler(),
        writer: @escaping (MIDIWriteOperation) throws -> Void
    ) {
        self.minimumDelay = minimumDelay
        self.clock = clock
        self.scheduler = scheduler
        self.writer = writer
    }

    public func enqueue(_ operation: MIDIWriteOperation) {
        lock.withLock {
            isCancelled = false
            pending.append(operation)
        }
        processNextIfPossible()
    }

    public func flush() {
        lock.withLock {
            scheduledTask?.cancel()
            scheduledTask = nil
            pending.removeAll()
        }
    }

    public func cancel() {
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
                let elapsed = clock.now - lastWriteTime
                let delay = minimumDelay - elapsed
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
        if shouldWrite {
            writeNext()
        }
    }

    private func writeNext() {
        let operation: MIDIWriteOperation? = lock.withLock {
            guard !pending.isEmpty, !isCancelled else { return nil }
            return pending.removeFirst()
        }

        guard let operation else { return }
        do {
            try writer(operation)
            lock.withLock {
                lastWriteTime = clock.now
            }
        } catch {
            recordError(error)
        }
        processNextIfPossible()
    }

    private func recordError(_ error: Error) {
        let handler = lock.withLock {
            storedLastError = error
            return storedOnError
        }
        handler?(error)
    }
}

private extension NSRecursiveLock {
    func withLock<T>(_ action: () throws -> T) rethrows -> T {
        lock()
        defer { unlock() }
        return try action()
    }
}
