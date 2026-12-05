import Foundation

/// A parsed cron expression.
///
/// Create one with the throwing initializer, which parses the raw text in an
/// explicit dialect:
///
///     let expr = try CronExpression(raw: "0 9 * * 1-5", dialect: .vixie)
///
/// The non-throwing `init(raw:)` is a convenience that parses as Vixie and
/// traps on invalid input; prefer the throwing initializer in library code.
public struct CronExpression: Sendable, Equatable {
    /// The raw expression text.
    public var raw: String
    /// The dialect the expression was parsed as.
    public var dialect: Dialect
    /// The parsed schedule.
    public var schedule: Schedule

    /// A plain-English description of the schedule this expression defines.
    ///
    ///     try CronExpression(raw: "0 9 * * 1-5", dialect: .vixie).description
    ///     // "At 09:00 every Monday through Friday"
    public var description: String {
        Describer.describe(schedule, dialect: dialect)
    }

    /// Parses `raw` in the given dialect. Throws `CronError.invalidExpression`
    /// with the field index and character position on the first problem.
    public init(raw: String, dialect: Dialect) throws {
        self.raw = raw
        self.dialect = dialect
        self.schedule = try Parser.parse(raw, dialect: dialect)
    }

    /// Convenience initializer that parses as Vixie. Traps on invalid input;
    /// use the throwing initializer to handle errors.
    public init(raw: String) {
        self.raw = raw
        self.dialect = .vixie
        do {
            self.schedule = try Parser.parse(raw, dialect: .vixie)
        } catch {
            fatalError("CronExpression(raw:) called with an invalid Vixie expression: \(raw)")
        }
    }
}
