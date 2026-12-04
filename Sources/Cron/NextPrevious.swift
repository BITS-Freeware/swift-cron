import Foundation

/// The next and previous matching times for a schedule, plus a lazy sequence
/// of upcoming times.
///
/// All matching is done in wall-clock time in the caller's time zone, using a
/// `Calendar` whose time zone is set to that zone. Day matching follows the
/// dialect's day-of-month / day-of-week rule (see `docs/decisions/0002`).
extension CronExpression {
    /// The next time strictly after `after` that matches the expression, in
    /// the given time zone.
    public func next(after: Date, in timeZone: TimeZone) throws -> Date {
        guard case let .fields(fields) = schedule else {
            throw CronError.notImplemented
        }
        return try Searcher(expression: self, fields: fields, timeZone: timeZone)
            .next(after: after)
    }

    /// The previous time strictly before `before` that matches the expression,
    /// in the given time zone.
    public func previous(before: Date, in timeZone: TimeZone) throws -> Date {
        guard case let .fields(fields) = schedule else {
            throw CronError.notImplemented
        }
        return try Searcher(expression: self, fields: fields, timeZone: timeZone)
            .previous(before: before)
    }

    /// A lazy sequence of the upcoming matching times, strictly after `after`,
    /// in the given time zone. Yields at most `count` times when given.
    public func upcoming(after: Date, in timeZone: TimeZone, count: Int? = nil) -> UpcomingSequence {
        UpcomingSequence(expression: self, after: after, timeZone: timeZone, count: count)
    }
}

/// A lazy, forward-only sequence of upcoming matching times.
public struct UpcomingSequence: Sequence {
    private let expression: CronExpression
    private let after: Date
    private let timeZone: TimeZone
    private let limit: Int?

    init(expression: CronExpression, after: Date, timeZone: TimeZone, count: Int?) {
        self.expression = expression
        self.after = after
        self.timeZone = timeZone
        self.limit = count
    }

    public func makeIterator() -> Iterator {
        Iterator(expression: expression, after: after, timeZone: timeZone, limit: limit)
    }

    public struct Iterator: IteratorProtocol {
        private let expression: CronExpression
        private let timeZone: TimeZone
        private var remaining: Int?
        private var cursor: Date

        init(expression: CronExpression, after: Date, timeZone: TimeZone, limit: Int?) {
            self.expression = expression
            self.timeZone = timeZone
            self.remaining = limit
            self.cursor = after
        }

        public mutating func next() -> Date? {
            guard let n = remaining, n > 0 else { return nil }
            do {
                let t = try expression.next(after: cursor, in: timeZone)
                cursor = t
                remaining = n - 1
                return t
            } catch {
                return nil
            }
        }
    }
}

/// The search state for one expression in one time zone.
internal struct Searcher {
    let expression: CronExpression
    let fields: Fields
    let timeZone: TimeZone
    let calendar: Calendar

    // Sorted matching hours and minutes for the schedule.
    private let hours: [Int]
    private let minutes: [Int]

    init(expression: CronExpression, fields: Fields, timeZone: TimeZone) {
        self.expression = expression
        self.fields = fields
        self.timeZone = timeZone
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        self.calendar = cal
        self.hours = Array(fields.hour.values).sorted()
        self.minutes = Array(fields.minute.values).sorted()
    }

    /// The next matching time strictly after `after`.
    func next(after: Date) throws -> Date {
        let ref = wallClock(after)
        // Start at the minute strictly after `after`.
        var y = ref.year, mo = ref.month, d = ref.day
        var floorH = ref.hour, floorM = ref.minute + 1
        if floorM > 59 { floorM = 0; floorH += 1 }
        if floorH > 23 { floorH = 0; d += 1 }
        let maxYear = horizonYear(reference: ref.year)
        var guardCount = 0
        while true {
            guardCount += 1
            if guardCount > 2_000_000 { throw CronError.noMatchingTime }
            guard let day = date(y: y, month: mo, day: d) else {
                // Invalid calendar date (e.g. 31st of a 30-day month): skip.
                advanceDay(&y, &mo, &d, by: 1)
                if y > maxYear { break }
                continue
            }
            if matchesDay(day) {
                if let t = firstTime(on: day, floorHour: floorH, floorMinute: floorM) {
                    return t
                }
            }
            advanceDay(&y, &mo, &d, by: 1)
            floorH = 0; floorM = 0
            if y > maxYear { break }
        }
        throw CronError.noMatchingTime
    }

    /// The previous matching time strictly before `before`.
    func previous(before: Date) throws -> Date {
        let ref = wallClock(before)
        // A candidate minute M is strictly before `before` iff M:00 < before.
        // If `before` has nonzero seconds, its own minute qualifies (M:00 <
        // M:ss); otherwise the candidate must be the prior minute.
        var y = ref.year, mo = ref.month, d = ref.day
        var ceilH = ref.hour
        var ceilM = ref.second > 0 ? ref.minute : ref.minute - 1
        if ceilM < 0 { ceilM = 59; ceilH -= 1 }
        if ceilH < 0 { ceilH = 23; d -= 1 }
        let minYear = minHorizonYear(reference: ref.year)
        var guardCount = 0
        while true {
            guardCount += 1
            if guardCount > 2_000_000 { throw CronError.noMatchingTime }
            guard let day = date(y: y, month: mo, day: d) else {
                advanceDay(&y, &mo, &d, by: -1)
                if y < minYear { break }
                continue
            }
            if matchesDay(day) {
                if let t = lastTime(on: day, ceilHour: ceilH, ceilMinute: ceilM) {
                    return t
                }
            }
            advanceDay(&y, &mo, &d, by: -1)
            ceilH = 23; ceilM = 59
            if y < minYear { break }
        }
        throw CronError.noMatchingTime
    }

    // MARK: - Day matching

    /// Whether the given calendar date matches the day-of-month / day-of-week
    /// rule for this schedule.
    private func matchesDay(_ date: Date) -> Bool {
        let c = calendar.dateComponents([.year, .month, .day, .weekday], from: date)
        let day = c.day!
        // Foundation weekday: 1 = Sunday ... 7 = Saturday.
        let dow = c.weekday! - 1 // 0 = Sunday ... 6 = Saturday.
        if let yearField = fields.year, !yearField.values.contains(c.year!) {
            return false
        }
        if !fields.month.values.contains(c.month!) { return false }

        let domRestricted = !fields.dayOfMonth.isBareStar && !fields.dayOfMonth.isQuestion
        let dowRestricted = !fields.dayOfWeek.isBareStar && !fields.dayOfWeek.isQuestion
        let domMatch = fields.dayOfMonth.values.contains(day)
        let dowMatch = fields.dayOfWeek.values.contains(dow)

        switch (domRestricted, dowRestricted) {
        case (true, true):
            // Vixie OR rule: the day matches if either matches.
            return domMatch || dowMatch
        case (true, false):
            return domMatch
        case (false, true):
            return dowMatch
        case (false, false):
            return true
        }
    }

    // MARK: - Within a day

    /// The first matching time on `day` at or after (floorHour, floorMinute).
    private func firstTime(on day: Date, floorHour: Int, floorMinute: Int) -> Date? {
        for h in hours {
            if h > floorHour {
                return make(day, hour: h, minute: minutes.first!)
            } else if h == floorHour {
                if let m = minutes.first(where: { $0 >= floorMinute }) {
                    return make(day, hour: h, minute: m)
                }
            }
        }
        return nil
    }

    /// The last matching time on `day` at or before (ceilHour, ceilMinute).
    private func lastTime(on day: Date, ceilHour: Int, ceilMinute: Int) -> Date? {
        for h in hours.reversed() {
            if h < ceilHour {
                return make(day, hour: h, minute: minutes.last!)
            } else if h == ceilHour {
                if let m = minutes.last(where: { $0 <= ceilMinute }) {
                    return make(day, hour: h, minute: m)
                }
            }
        }
        return nil
    }

    // MARK: - Date construction

    /// A valid date for (year, month, day) in the time zone, or nil if the day
    /// does not exist in that month.
    private func date(y: Int, month: Int, day: Int) -> Date? {
        guard let d = calendar.date(from: DateComponents(year: y, month: month, day: day)) else {
            return nil
        }
        // Round-trip: if the day does not exist (e.g. 31st of a 30-day month),
        // Foundation normalizes it, so the day will not match.
        let c = calendar.dateComponents([.day], from: d)
        return c.day == day ? d : nil
    }

    /// Advance (year, month, day) by `delta` days, carrying across month and
    /// year boundaries.
    private func advanceDay(_ y: inout Int, _ mo: inout Int, _ d: inout Int, by delta: Int) {
        // Use a valid anchor: the first of the month, then add days.
        let anchor = calendar.date(from: DateComponents(year: y, month: mo, day: 1))!
        let target = calendar.date(byAdding: .day, value: d - 1 + delta, to: anchor)!
        let c = calendar.dateComponents([.year, .month, .day], from: target)
        y = c.year!; mo = c.month!; d = c.day!
    }

    /// Build a Date at (hour, minute) on the given day.
    private func make(_ day: Date, hour: Int, minute: Int) -> Date {
        let c = calendar.dateComponents([.year, .month, .day], from: day)
        return calendar.date(from: DateComponents(year: c.year, month: c.month,
                                                  day: c.day, hour: hour, minute: minute))!
    }

    // MARK: - Wall clock

    private struct WallClock {
        let year: Int
        let month: Int
        let day: Int
        let hour: Int
        let minute: Int
        let second: Int
    }

    private func wallClock(_ date: Date) -> WallClock {
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        return WallClock(year: c.year!, month: c.month!, day: c.day!,
                         hour: c.hour!, minute: c.minute!, second: c.second!)
    }

    // MARK: - Horizon

    /// The furthest year to search forward.
    private func horizonYear(reference: Int) -> Int {
        if let yearField = fields.year {
            return max(yearField.values.max() ?? reference, reference + 400)
        }
        return reference + 400
    }

    /// The earliest year to search backward.
    private func minHorizonYear(reference: Int) -> Int {
        if let yearField = fields.year {
            return min(yearField.values.min() ?? reference, reference - 400)
        }
        return reference - 400
    }
}
