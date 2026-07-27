public struct AutomaticRefreshPowerState: Sendable {
    public private(set) var isSuspended = false
    public private(set) var generation: UInt64 = 0
    public private(set) var wakeRefreshPending = false

    public init() {}

    @discardableResult
    public mutating func suspend() -> Bool {
        guard !isSuspended else { return false }
        generation &+= 1
        isSuspended = true
        wakeRefreshPending = false
        return true
    }

    @discardableResult
    public mutating func resume() -> Bool {
        guard isSuspended else { return false }
        generation &+= 1
        isSuspended = false
        wakeRefreshPending = true
        return true
    }

    public mutating func refreshDidStart() {
        wakeRefreshPending = false
    }
}
