import Foundation

/// The cron dialect an expression is written in. Dialects are explicit options,
/// never guessed: the same text can be valid in more than one dialect with a
/// different meaning, so the caller always chooses.
public enum Dialect: Sendable, Equatable, CaseIterable {
    /// Five fields, no names, no steps on a single value, no `?`.
    case posix
    /// Vixie/cronie: five fields, month and weekday names, steps, `@hourly`
    /// and friends, `@reboot` (parsed but never scheduled).
    case vixie
    /// Six or seven fields (seconds and optional year), `?`, `L`, `W`, `#`.
    case quartz
}

/// A named macro such as `@hourly`. `reboot` is parsed but never scheduled.
public enum Macro: Sendable, Equatable {
    case reboot
    case hourly
    case daily
    case weekly
    case monthly
    case yearly
}

/// A Quartz day form: a day-of-month or day-of-week field that names a day
/// computed per month rather than a fixed set of values. These are the
/// special `L`, `W` and `#` forms (see `docs/decisions/0005`).
public enum DayForm: Sendable, Equatable {
    /// `L` — the last day of the month.
    case lastDay
    /// `L-n` — `n` days before the last day of the month.
    case lastDayMinus(Int)
    /// `nW` — the nearest weekday to day `n` of the month.
    case nearestWeekday(Int)
    /// `xL` — the last occurrence of weekday `x` (1 = Sunday … 7 = Saturday)
    /// in the month.
    case lastWeekday(Int)
    /// `LW` — the last weekday (Monday–Friday) of the month.
    case lastWeekdayOfMonth
    /// `x#n` — the `n`th occurrence of weekday `x` (1 = Sunday … 7 = Saturday)
    /// in the month.
    case nthWeekday(weekday: Int, n: Int)
}

/// One parsed field: the set of matching values plus flags for the special
/// "no specific value" forms.
public struct ParsedField: Sendable, Equatable {
    /// The matching values, normalized (Vixie dow 7 is stored as 0).
    public var values: Set<Int>
    /// True only if the field was a bare `*` (the whole field is `*`). This
    /// is what the Vixie day-of-month/day-of-week OR rule uses: a field is
    /// "restricted" iff it is NOT a bare `*`. So `*/2` is restricted.
    public var isBareStar: Bool
    /// True if the field was `?` (Quartz only).
    public var isQuestion: Bool
    /// A Quartz day form (`L`, `W`, `#`), if the field used one. `nil` for
    /// every other field and dialect. When set, `values` is empty.
    public var dayForm: DayForm?
}

/// The parsed fields of a schedule. `second` and `year` are present only for
/// Quartz.
public struct Fields: Sendable, Equatable {
    public var second: ParsedField?
    public var minute: ParsedField
    public var hour: ParsedField
    public var dayOfMonth: ParsedField
    public var month: ParsedField
    public var dayOfWeek: ParsedField
    public var year: ParsedField?
}

/// What a parsed expression schedules.
public enum Schedule: Sendable, Equatable {
    /// A macro such as `@hourly` or `@reboot`.
    case macro(Macro)
    /// A field-based schedule.
    case fields(Fields)
}

/// The description of a single field, used by the parser to validate and
/// normalize it.
struct FieldSpec {
    let name: String
    let index: Int
    let min: Int
    let max: Int
    /// Whether the field accepts month/weekday names.
    let names: [String: Int]
    /// Whether the field accepts `?` (Quartz day-of-month / day-of-week).
    let allowsQuestion: Bool
    /// Whether a single value may carry a step (`5/15`). POSIX does not.
    let allowsValueStep: Bool
}
