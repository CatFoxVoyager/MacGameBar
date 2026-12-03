import Foundation

public protocol MonotonicClock: Sendable {
    var now: TimeInterval { get }
    var wallDate: Date { get }
}

public struct SystemMonotonicClock: MonotonicClock {
    public init() {}

    public var now: TimeInterval {
        ProcessInfo.processInfo.systemUptime
    }

    public var wallDate: Date {
        Date()
    }
}
