import Foundation

/// A parsed cron expression. The full parser lands in M1; this is the
/// placeholder type so the package builds and tests run from M0.
public struct CronExpression: Sendable, Equatable {
    /// The raw expression text.
    public var raw: String

    public init(raw: String) {
        self.raw = raw
    }
}
