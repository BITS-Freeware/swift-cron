import Foundation

/// Turns a parsed schedule into a plain-English description.
///
/// The description is built from the *resolved* value sets the parser
/// produces, so `1-5` and `1,2,3,4,5` describe the same schedule. A set is
/// phrased as a range when it is contiguous, as a step when it is a clean
/// arithmetic progression, and as a list otherwise.
enum Describer {
    /// A readable English description of `schedule` parsed in `dialect`.
    ///
    /// The dialect matters for day-of-week: Vixie/POSIX numbers Sunday as 0
    /// (with 7 normalized to 0 by the parser) while Quartz numbers it as 1, so
    /// the same value set reads differently in each.
    static func describe(_ schedule: Schedule, dialect: Dialect) -> String {
        let s: String
        switch schedule {
        case .macro(let m):
            s = describeMacro(m)
        case .fields(let f):
            s = describeFields(f, dialect: dialect)
        }
        // Capitalize the first letter for a sentence-style description.
        guard let first = s.first else { return s }
        return first.uppercased() + s.dropFirst()
    }

    // MARK: - Macros

    private static func describeMacro(_ m: Macro) -> String {
        switch m {
        case .reboot: return "At system reboot"
        case .hourly: return "Every hour"
        case .daily: return "Every day at midnight"
        case .weekly: return "Every week at midnight"
        case .monthly: return "Every month at midnight"
        case .yearly: return "Every year at midnight"
        }
    }

    // MARK: - Field-based schedules

    private static func describeFields(_ f: Fields, dialect: Dialect) -> String {
        let isQuartz = f.second != nil
        var parts: [String] = []

        // Time-of-day: second (Quartz), minute, hour.
        if isQuartz {
            parts.append(describeTime(f))
        } else {
            parts.append(describeTimeVixie(f))
        }

        // Day: day-of-month, month, day-of-week (with the OR rule).
        let day = describeDay(f, dialect: dialect)
        if !day.isEmpty {
            parts.append(day)
        }

        // Year (Quartz only). A bare `*` means every year: nothing to say.
        if let year = f.year, !year.isBareStar {
            parts.append(describeYear(year))
        }

        return parts.joined(separator: " ")
    }

    /// Quartz time-of-day: "every second", "at HH:MM:SS", a stepped form, or
    /// an explicit component listing for the multi-dimensional cases.
    private static func describeTime(_ f: Fields) -> String {
        guard let second = f.second else { return "" }
        let minute = f.minute
        let hour = f.hour

        // All three unrestricted: every second.
        if second.isBareStar && minute.isBareStar && hour.isBareStar {
            return "every second"
        }

        // All single: "at HH:MM:SS".
        if second.values.count == 1, minute.values.count == 1, hour.values.count == 1 {
            return "at \(pad(hour.values.min()!)):\(pad(minute.values.min()!)):\(pad(second.values.min()!))"
        }

        // Stepped minute within a contiguous hour range:
        // "every 15 minutes, between 08:00 and 17:59". A bare-star hour is
        // unrestricted (all 24 values are contiguous), so it must not take
        // this branch — that is the "hour unrestricted" case below.
        if second.values.count == 1,
            let s = stepPhrase(minute, unit: "minute"),
            !hour.isBareStar,
            hour.values.count >= 2,
            hour.values.max()! - hour.values.min()! == hour.values.count - 1 {
            let h1 = hour.values.min()!, h2 = hour.values.max()!
            return "\(s), between \(pad(h1)):00 and \(pad(h2)):59"
        }

        // Stepped minute, hour unrestricted: "every 15 minutes".
        if second.values.count == 1, hour.isBareStar,
            let s = stepPhrase(minute, unit: "minute") {
            return s
        }

        // Stepped minute, hour a single value: "every 5 minutes at 09:00:SS".
        if second.values.count == 1, hour.values.count == 1,
            let s = stepPhrase(minute, unit: "minute") {
            let h = hour.values.min()!
            return "\(s) at \(pad(h)):00:\(pad(second.values.min()!))"
        }

        // Fixed second and minute, a set of hours: "at HH:MM:SS every <hours>".
        if second.values.count == 1, minute.values.count == 1 {
            let h = hour.values.min()!, m = minute.values.min()!, s = second.values.min()!
            let hrs = describeValues(hour, unit: "hour", format: { pad($0) })
            return "at \(pad(h)):\(pad(m)):\(pad(s)) every \(hrs)"
        }

        // General: an explicit, unambiguous component listing.
        var parts: [String] = []
        parts.append("second " + describeValues(second, unit: "second", format: { pad($0) }))
        parts.append("minute " + describeValues(minute, unit: "minute", format: { pad($0) }))
        parts.append("hour " + describeValues(hour, unit: "hour", format: { pad($0) }))
        return "at " + parts.joined(separator: ", ")
    }

    /// Vixie/POSIX time-of-day: "every minute", "at HH:MM", a stepped form,
    /// or a minute-within-hour phrasing.
    private static func describeTimeVixie(_ f: Fields) -> String {
        let minute = f.minute
        let hour = f.hour

        if hour.isBareStar && minute.isBareStar {
            return "every minute"
        }
        if hour.isBareStar {
            if let s = stepPhrase(minute, unit: "minute") { return s }
            let mins = describeValues(minute, unit: "minute", format: { pad($0) })
            return "at minute \(mins) of every hour"
        }
        if minute.isBareStar {
            if let s = stepPhrase(hour, unit: "hour") { return s }
            let hrs = describeValues(hour, unit: "hour", format: { pad($0) })
            return "every minute at hour \(hrs)"
        }
        if hour.values.count == 1, minute.values.count == 1 {
            return "at \(pad(hour.values.min()!)):\(pad(minute.values.min()!))"
        }
        // Stepped minute within a contiguous hour range:
        // "every 15 minutes, between 08:00 and 17:59".
        if let s = stepPhrase(minute, unit: "minute"),
            hour.values.count >= 2,
            hour.values.max()! - hour.values.min()! == hour.values.count - 1 {
            let h1 = hour.values.min()!, h2 = hour.values.max()!
            return "\(s), between \(pad(h1)):00 and \(pad(h2)):59"
        }
        // Stepped hour, minute a single value: "every 3 hours at minute 00".
        if minute.values.count == 1, let s = stepPhrase(hour, unit: "hour") {
            return "\(s) at minute \(pad(minute.values.min()!))"
        }
        // General: a set of minutes within a set of hours.
        let mins = describeValues(minute, unit: "minute", format: { pad($0) })
        let hrs = describeValues(hour, unit: "hour", format: { pad($0) })
        return "at \(mins) past \(hrs)"
    }

    /// "every <step> <unit>s" for a clean stepped field, or nil.
    ///
    /// A stepped field resolves to an arithmetic progression. When it starts
    /// at 0 the phrase is just "every <step> <unit>s"; otherwise the start is
    /// given. Requires at least three values so a two-value list is not
    /// mistaken for a step.
    private static func stepPhrase(_ field: ParsedField, unit: String) -> String? {
        let values = field.values.sorted()
        guard let step = progressionStep(values) else { return nil }
        let plural = unit + "s"
        if values.first! == 0 {
            return "every \(step) \(plural)"
        }
        return "every \(step) \(plural) starting at \(pad(values.first!))"
    }

    /// The day clause: day-of-month, month, day-of-week. Returns "" when the
    /// schedule is "every day" (dom and dow both unrestricted, no day form).
    private static func describeDay(_ f: Fields, dialect: Dialect) -> String {
        let dom = f.dayOfMonth
        let dow = f.dayOfWeek
        let month = f.month

        // A day form (Quartz L/W/#) makes the day specific even though the
        // field is not a bare star.
        let domForm = dom.dayForm
        let dowForm = dow.dayForm
        let domValues = !dom.isBareStar && !dom.isQuestion && dom.dayForm == nil
        let dowValues = !dow.isBareStar && !dow.isQuestion && dow.dayForm == nil
        let monthRestricted = !month.isBareStar

        // Nothing day-specific: every day.
        if domForm == nil && dowForm == nil && !domValues && !dowValues
            && !monthRestricted {
            return ""
        }

        var dayParts: [String] = []

        // Day-of-month: a day form, or a value set.
        if let form = domForm {
            dayParts.append(describeDayForm(form, in: .dayOfMonth))
        } else if domValues {
            let doms = describeValues(dom, unit: "day", format: { String($0) })
            dayParts.append("on day \(doms) of the month")
        }

        // Day-of-week: a day form, or a value set.
        if let form = dowForm {
            dayParts.append(describeDayForm(form, in: .dayOfWeek))
        } else if dowValues {
            dayParts.append(describeWeekday(dow, isQuartz: dialect == .quartz))
        }

        // The Vixie/POSIX OR rule (decision 0002): when both dom and dow are
        // value-restricted, a day matches if EITHER matches. Join with "or".
        // (Day forms are Quartz-only, so this never mixes with a form.)
        if dayParts.count == 2 && dialect != .quartz {
            dayParts = [dayParts[0] + " or " + dayParts[1]]
        }

        // Month.
        var monthPart = ""
        if monthRestricted {
            monthPart = describeMonth(month)
        }

        // Combine day parts and month.
        var out = dayParts.joined(separator: " ")
        if !out.isEmpty && !monthPart.isEmpty {
            out += " " + monthPart
        } else if out.isEmpty {
            out = monthPart
        }
        return out
    }

    // MARK: - Value-set phrasing

    /// Describes a single field's value set as a noun phrase.
    /// - Parameters:
    ///   - field: the parsed field.
    ///   - unit: the unit name ("minute", "hour", "second", "day").
    ///   - format: how to render one value (e.g. zero-pad hours/minutes).
    private static func describeField(_ field: ParsedField, unit: String,
                                      format: (Int) -> String) -> String {
        if field.isBareStar {
            return "every \(unit)"
        }
        return describeValues(field, unit: unit, format: format)
    }

    /// Describes a value set: "every <unit>" when unrestricted, a range when
    /// contiguous, a step when a clean progression, a list otherwise.
    private static func describeValues(_ field: ParsedField, unit: String,
                                       format: (Int) -> String) -> String {
        let values = field.values.sorted()
        guard !values.isEmpty else { return "never" }

        if values.count == 1 {
            return format(values[0])
        }

        // Contiguous run: "a to b".
        if values.last! - values.first! == values.count - 1 {
            return "\(format(values.first!)) to \(format(values.last!))"
        }

        // Clean arithmetic progression: "every <step> <unit>s starting at <a>".
        if let step = progressionStep(values) {
            return "every \(step) \(unit)s starting at \(format(values.first!))"
        }

        // Otherwise list them.
        return values.map(format).joined(separator: ", ")
    }

    /// Returns the common step of a sorted arithmetic progression, or nil.
    private static func progressionStep(_ values: [Int]) -> Int? {
        guard values.count >= 3 else { return nil }
        let step = values[1] - values[0]
        guard step > 1 else { return nil }
        for i in 2..<values.count where values[i] - values[i - 1] != step {
            return nil
        }
        return step
    }

    // MARK: - Weekdays

    /// Vixie/POSIX weekday names, 0 = Sunday … 6 = Saturday.
    private static let vixieWeekdayNames = [
        "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"
    ]

    /// Quartz weekday names, 1 = Sunday … 7 = Saturday.
    private static let quartzWeekdayNames = [
        "", "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"
    ]

    private static func describeWeekday(_ field: ParsedField, isQuartz: Bool) -> String {
        // Vixie/POSIX numbers Sunday as 0 (7 is normalized to 0 by the parser);
        // Quartz numbers it as 1.
        let namesFor: (Int) -> String = { v in
            isQuartz ? quartzWeekdayNames[v] : vixieWeekdayNames[v]
        }
        let values = field.values.sorted()
        // Contiguous weekdays read as a range of names.
        if values.count >= 2 && values.last! - values.first! == values.count - 1 {
            return "every \(namesFor(values.first!)) through \(namesFor(values.last!))"
        }
        return "every " + values.map(namesFor).joined(separator: ", ")
    }

    // MARK: - Months

    private static let monthNames = [
        "", "January", "February", "March", "April", "May", "June",
        "July", "August", "September", "October", "November", "December"
    ]

    private static func describeMonth(_ field: ParsedField) -> String {
        let values = field.values.sorted()
        if values.count == 1 {
            return "in \(monthNames[values[0]])"
        }
        if values.last! - values.first! == values.count - 1 {
            return "from \(monthNames[values.first!]) to \(monthNames[values.last!])"
        }
        return "in " + values.map { monthNames[$0] }.joined(separator: ", ")
    }

    // MARK: - Quartz day forms

    private enum DayFormField { case dayOfMonth, dayOfWeek }

    private static func describeDayForm(_ form: DayForm, in field: DayFormField) -> String {
        switch form {
        case .lastDay:
            return "on the last day of the month"
        case .lastDayMinus(let n):
            return "on the \(n) day(s) before the last day of the month"
        case .nearestWeekday(let n):
            return "on the nearest weekday to day \(n) of the month"
        case .lastWeekdayOfMonth:
            return "on the last weekday of the month"
        case .lastWeekday(let weekday):
            return "on the last \(quartzWeekdayNames[weekday]) of the month"
        case .nthWeekday(let weekday, let n):
            return "on the \(ordinal(n)) \(quartzWeekdayNames[weekday]) of the month"
        }
    }

    /// "1st", "2nd", "3rd", "4th", …
    private static func ordinal(_ n: Int) -> String {
        switch n {
        case 1: return "1st"
        case 2: return "2nd"
        case 3: return "3rd"
        default: return "\(n)th"
        }
    }

    // MARK: - Year

    private static func describeYear(_ field: ParsedField) -> String {
        let values = field.values.sorted()
        if values.count == 1 {
            return "in \(values[0])"
        }
        if values.last! - values.first! == values.count - 1 {
            return "from \(values.first!) to \(values.last!)"
        }
        return "in " + values.map { String($0) }.joined(separator: ", ")
    }

    // MARK: - Formatting

    private static func pad(_ n: Int) -> String {
        String(format: "%02d", n)
    }
}
