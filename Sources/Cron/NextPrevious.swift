import Foundation

extension CronExpression {
    /// The next time strictly after `after` that matches the expression, in
    /// the given time zone. M0 placeholder: not implemented yet.
    public func next(after: Date, in timeZone: TimeZone) throws -> Date {
        throw CronError.notImplemented
    }

    /// The previous time strictly before `before` that matches the
    /// expression, in the given time zone. M0 placeholder: not implemented
    /// yet.
    public func previous(before: Date, in timeZone: TimeZone) throws -> Date {
        throw CronError.notImplemented
    }
}
