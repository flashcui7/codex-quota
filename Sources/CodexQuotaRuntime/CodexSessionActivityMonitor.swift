import CoreServices
import Foundation

public actor CodexSessionActivityMonitor {
    private let directoryURL: URL
    private let latency: CFTimeInterval
    private let queue = DispatchQueue(
        label: "com.cui.codexquota.session-activity",
        qos: .utility
    )

    private var stream: FSEventStreamRef?
    private var handler: SessionActivityHandler?

    public init(directoryURL: URL, latency: CFTimeInterval = 0.2) {
        self.directoryURL = directoryURL
        self.latency = latency
    }

    public func start(
        onActivity: @escaping @Sendable () async -> Void
    ) {
        guard stream == nil,
              FileManager.default.fileExists(atPath: directoryURL.path)
        else {
            return
        }

        let handler = SessionActivityHandler(operation: onActivity)
        var context = FSEventStreamContext(
            version: 0,
            info: Unmanaged.passUnretained(handler).toOpaque(),
            retain: nil,
            release: nil,
            copyDescription: nil
        )
        let flags = FSEventStreamCreateFlags(
            kFSEventStreamCreateFlagUseCFTypes
                | kFSEventStreamCreateFlagFileEvents
                | kFSEventStreamCreateFlagNoDefer
        )

        guard let stream = FSEventStreamCreate(
            kCFAllocatorDefault,
            codexSessionActivityCallback,
            &context,
            [directoryURL.path] as CFArray,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
            latency,
            flags
        ) else {
            return
        }

        self.handler = handler
        self.stream = stream
        FSEventStreamSetDispatchQueue(stream, queue)
        guard FSEventStreamStart(stream) else {
            stopStream(stream)
            self.stream = nil
            self.handler = nil
            return
        }
    }

    public func stop() {
        guard let stream else { return }
        stopStream(stream)
        self.stream = nil
        handler = nil
    }

    private func stopStream(_ stream: FSEventStreamRef) {
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
    }
}

private final class SessionActivityHandler: @unchecked Sendable {
    let operation: @Sendable () async -> Void

    init(operation: @escaping @Sendable () async -> Void) {
        self.operation = operation
    }

    func signal() {
        let operation = self.operation
        Task {
            await operation()
        }
    }
}

private func codexSessionActivityCallback(
    _ streamRef: ConstFSEventStreamRef,
    _ clientCallBackInfo: UnsafeMutableRawPointer?,
    _ numEvents: Int,
    _ eventPaths: UnsafeMutableRawPointer,
    _ eventFlags: UnsafePointer<FSEventStreamEventFlags>,
    _ eventIds: UnsafePointer<FSEventStreamEventId>
) {
    guard numEvents > 0, let clientCallBackInfo else { return }
    for index in 0..<numEvents {
        if eventFlags[index] & FSEventStreamEventFlags(
            kFSEventStreamEventFlagHistoryDone
        ) == 0 {
            Unmanaged<SessionActivityHandler>
                .fromOpaque(clientCallBackInfo)
                .takeUnretainedValue()
                .signal()
            return
        }
    }
}
