import Foundation

public protocol BLEScheduledTask: AnyObject {
    func cancel()
}

public protocol BLEScheduler: AnyObject {
    @discardableResult
    func schedule(after interval: TimeInterval, _ action: @escaping () -> Void) -> BLEScheduledTask
}

public final class DispatchBLEScheduler: BLEScheduler {
    public init() {}

    @discardableResult
    public func schedule(after interval: TimeInterval, _ action: @escaping () -> Void) -> BLEScheduledTask {
        let workItem = DispatchWorkItem(block: action)
        DispatchQueue.main.asyncAfter(deadline: .now() + interval, execute: workItem)
        return DispatchScheduledTask(workItem: workItem)
    }
}

private final class DispatchScheduledTask: BLEScheduledTask {
    private let workItem: DispatchWorkItem

    init(workItem: DispatchWorkItem) {
        self.workItem = workItem
    }

    func cancel() {
        workItem.cancel()
    }
}
