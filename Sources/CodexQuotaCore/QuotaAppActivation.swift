public struct QuotaAppActivation: Equatable, Sendable {
    public enum Mode: Equatable, Sendable { case following, inspection, exit }

    public private(set) var mode: Mode
    private var codexRunning: Bool

    public init(backgroundLaunch: Bool, codexRunning: Bool, suppressed: Bool) {
        self.codexRunning = codexRunning
        if codexRunning && !suppressed {
            mode = .following
        } else {
            mode = backgroundLaunch ? .exit : .inspection
        }
    }

    public var showsMenuBar: Bool { mode == .following }
    public var shouldExitAfterWindowCloses: Bool { mode != .following }

    public mutating func requestInspection() {
        if mode == .exit { mode = .inspection }
    }

    /// The app owns this transition too: it must not race the launcher's marker cleanup.
    @discardableResult
    public mutating func codexDidLaunch() -> Bool {
        guard !codexRunning else { return false }
        codexRunning = true
        mode = .following
        return true
    }

    public mutating func codexDidTerminate(lastInstance: Bool) {
        guard lastInstance else { return }
        codexRunning = false
        mode = .exit
    }
}
