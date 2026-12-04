import Foundation

/// Errors thrown by the `Cron` API.
public enum CronError: Error, Equatable, Sendable {
    /// The feature is not implemented yet (M0 placeholder).
    case notImplemented
    /// The expression is invalid. `field` is the 0-based field index and
    /// `position` the character offset in the raw string where the problem
    /// was found.
    case invalidExpression(field: Int, position: Int, reason: String)
    /// The expression has no matching time (for example `0 0 30 2 *`).
    case noMatchingTime
}
