import Foundation

/// The next and previous matching times for a schedule, plus a lazy sequence
/// of upcoming times.
///
/// All matching is done in wall-clock time in the caller's time zone, using a
/// `Calendar` whose time zone is set to that zone. Day matching follows the
/// dialect's day-of-month / day-of-week rule (see `docs/decisions/0002`).
extension CronExpression {
    /// The next time strictly after `after` that matches the expression, in
    /// the given time zone, using the given daylight-saving policy.
    public func next(after: Date, in timeZone: TimeZone, dstPolicy: DSTPolicy = .cronie) throws -> Date {
        guard case let .fields(fields) = schedule else {
            throw CronError.notImplemented
        }
        return try Searcher(expression: self, fields: fields, timeZone: timeZone, dstPolicy: dstPolicy)
            .next(after: after)
    }

    /// The previous time strictly before `before` that matches the expression,
    /// in the given time zone, using the given daylight-saving policy.
    public func previous(before: Date, in timeZone: TimeZone, dstPolicy: DSTPolicy = .cronie) throws -> Date {
        guard case let .fields(fields) = schedule else {
            throw CronError.notImplemented
        }
        return try Searcher(expression: self, fields: fields, timeZone: timeZone, dstPolicy: dstPolicy)
            .previous(before: before)
    }

    /// A lazy sequence of the upcoming matching times, strictly after `after`,
    /// in the given time zone, using the given daylight-saving policy. Yields
    /// at most `count` times when given.
    public func upcoming(after: Date, in timeZone: TimeZone, dstPolicy: DSTPolicy = .cronie, count: Int? = nil) -> UpcomingSequence {
        UpcomingSequence(expression: self, after: after, timeZone: timeZone, dstPolicy: dstPolicy, count: count)
    }
}

/// A lazy, forward-only sequence of upcoming matching times.
public struct UpcomingSequence: Sequence {
    private let expression: CronExpression
    private let after: Date
    private let timeZone: TimeZone
    private let dstPolicy: DSTPolicy
    private let limit: Int?

    init(expression: CronExpression, after: Date, timeZone: TimeZone, dstPolicy: DSTPolicy, count: Int?) {
        self.expression = expression
        self.after = after
        self.timeZone = timeZone
        self.dstPolicy = dstPolicy
        self.limit = count
    }

    public func makeIterator() -> Iterator {
        Iterator(expression: expression, after: after, timeZone: timeZone, dstPolicy: dstPolicy, limit: limit)
    }

    public struct Iterator: IteratorProtocol {
        private let expression: CronExpression
        private let timeZone: TimeZone
        private let dstPolicy: DSTPolicy
        private var remaining: Int?
        private var cursor: Date

        init(expression: CronExpression, after: Date, timeZone: TimeZone, dstPolicy: DSTPolicy, limit: Int?) {
            self.expression = expression
            self.timeZone = timeZone
            self.dstPolicy = dstPolicy
            self.remaining = limit
            self.cursor = after
        }

        public mutating func next() -> Date? {
            guard let n = remaining, n > 0 else { return nil }
            do {
                let t = try expression.next(after: cursor, in: timeZone, dstPolicy: dstPolicy)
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
    let dstPolicy: DSTPolicy

    // Sorted matching hours, minutes and seconds for the schedule. Vixie and
    // POSIX have no seconds field, so seconds is always [0] (a match is at the
    // top of the minute); Quartz carries its parsed seconds field.
    private let hours: [Int]
    private let minutes: [Int]
    private let seconds: [Int]

    init(expression: CronExpression, fields: Fields, timeZone: TimeZone, dstPolicy: DSTPolicy) {
        self.expression = expression
        self.fields = fields
        self.timeZone = timeZone
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        self.calendar = cal
        self.dstPolicy = dstPolicy
        self.hours = Array(fields.hour.values).sorted()
        self.minutes = Array(fields.minute.values).sorted()
        self.seconds = fields.second.map { Array($0.values).sorted() } ?? [0]
    }

    /// The next matching time strictly after `after`.
    func next(after: Date) throws -> Date {
        let ref = wallClock(after)
        // The floor is the smallest wall time strictly after `after`:
        // (hour, minute, second) + 1 second, with carries.
        var y = ref.year, mo = ref.month, d = ref.day
        var floorH = ref.hour, floorM = ref.minute, floorS = ref.second + 1
        if floorS > 59 { floorS = 0; floorM += 1 }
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
                if let t = firstTime(on: day, floorHour: floorH, floorMinute: floorM, floorSecond: floorS) {
                    return t
                }
            }
            advanceDay(&y, &mo, &d, by: 1)
            floorH = 0; floorM = 0; floorS = 0
            if y > maxYear { break }
        }
        throw CronError.noMatchingTime
    }

    /// The previous matching time strictly before `before`.
    func previous(before: Date) throws -> Date {
        let ref = wallClock(before)
        // The ceiling is the largest wall time strictly before `before`:
        // (hour, minute, second) - 1 second, with borrows.
        var y = ref.year, mo = ref.month, d = ref.day
        var ceilH = ref.hour, ceilM = ref.minute, ceilS = ref.second
        if ceilS == 0 {
            ceilS = 59
            if ceilM == 0 { ceilM = 59; ceilH -= 1 } else { ceilM -= 1 }
        } else {
            ceilS -= 1
        }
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
                if let t = lastTime(on: day, ceilHour: ceilH, ceilMinute: ceilM, ceilSecond: ceilS) {
                    return t
                }
            }
            advanceDay(&y, &mo, &d, by: -1)
            ceilH = 23; ceilM = 59; ceilS = 59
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

        // Quartz: exactly one of dom/dow is a day form (`L`, `W`, `#`); the
        // other is `?`. Resolve the form to a concrete day and compare.
        if expression.dialect == .quartz {
            if let form = fields.dayOfMonth.dayForm {
                return quartzDay(form: form, year: c.year!, month: c.month!) == day
            }
            if let form = fields.dayOfWeek.dayForm {
                return quartzDay(form: form, year: c.year!, month: c.month!) == day
            }
            // No day form: the `?` field is unrestricted (empty values, so it
            // never matches) and the other field is a plain value set. Quartz
            // day-of-week is 1 = Sunday … 7 = Saturday, which is exactly the
            // Foundation weekday numbering, so compare against it directly.
            return fields.dayOfMonth.values.contains(day)
                || fields.dayOfWeek.values.contains(c.weekday!)
        }

        // Vixie/POSIX.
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

    /// Resolves a Quartz day form to a concrete day-of-month for the given
    /// year and month, or nil if the form cannot be satisfied in that month
    /// (e.g. the 5th Saturday of a month that has only four).
    private func quartzDay(form: DayForm, year: Int, month: Int) -> Int? {
        let first = calendar.date(from: DateComponents(year: year, month: month, day: 1))!
        guard let lastDay = calendar.range(of: .day, in: .month, for: first)?.count else {
            return nil
        }
        // Foundation weekday: 1 = Sunday ... 7 = Saturday — the same numbering
        // as Quartz day-of-week.
        func weekday(of day: Int) -> Int {
            let d = calendar.date(from: DateComponents(year: year, month: month, day: day))!
            return calendar.component(.weekday, from: d)
        }
        switch form {
        case .lastDay:
            return lastDay
        case .lastDayMinus(let n):
            let d = lastDay - n
            return d >= 1 ? d : nil
        case .nearestWeekday(let n):
            guard n >= 1, n <= lastDay else { return nil }
            let wd = weekday(of: n)
            if wd == 7 { // Saturday: back to Friday, or forward to Monday.
                return n - 1 >= 1 ? n - 1 : n + 2
            } else if wd == 1 { // Sunday: forward to Monday, or back to Friday.
                return n + 1 <= lastDay ? n + 1 : n - 2
            }
            return n
        case .lastWeekday(let x):
            var d = lastDay
            while d >= 1 {
                if weekday(of: d) == x { return d }
                d -= 1
            }
            return nil
        case .lastWeekdayOfMonth:
            // Last weekday (Mon–Fri) of the month.
            var d = lastDay
            while d >= 1 {
                let wd = weekday(of: d)
                if wd >= 2 && wd <= 6 { return d }
                d -= 1
            }
            return nil
        case .nthWeekday(weekday: let x, n: let k):
            var d = 1, count = 0
            while d <= lastDay {
                if weekday(of: d) == x {
                    count += 1
                    if count == k { return d }
                }
                d += 1
            }
            return nil
        }
    }

    // MARK: - Within a day

    /// The first matching time on `day` at or after (floorHour, floorMinute,
    /// floorSecond).
    private func firstTime(on day: Date, floorHour: Int, floorMinute: Int,
                           floorSecond: Int) -> Date? {
        for h in hours {
            if h > floorHour {
                return make(day, hour: h, minute: minutes.first!, second: seconds.first!)
            } else if h == floorHour {
                for m in minutes {
                    if m > floorMinute {
                        return make(day, hour: h, minute: m, second: seconds.first!)
                    } else if m == floorMinute {
                        if let s = seconds.first(where: { $0 >= floorSecond }) {
                            return make(day, hour: h, minute: m, second: s)
                        }
                    }
                }
            }
        }
        return nil
    }

    /// The last matching time on `day` at or before (ceilHour, ceilMinute,
    /// ceilSecond).
    private func lastTime(on day: Date, ceilHour: Int, ceilMinute: Int,
                          ceilSecond: Int) -> Date? {
        for h in hours.reversed() {
            if h < ceilHour {
                return make(day, hour: h, minute: minutes.last!, second: seconds.last!)
            } else if h == ceilHour {
                for m in minutes.reversed() {
                    if m < ceilMinute {
                        return make(day, hour: h, minute: m, second: seconds.last!)
                    } else if m == ceilMinute {
                        if let s = seconds.last(where: { $0 <= ceilSecond }) {
                            return make(day, hour: h, minute: m, second: s)
                        }
                    }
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

    /// Build a Date at (hour, minute) on the given day, applying the
    /// daylight-saving policy.
    ///
    /// A wall time can be valid (one instant), repeated by a fall-back
    /// (two instants — an overlap), or skipped by a spring-forward (no
    /// instant — a gap). Foundation's `calendar.date(from:)` resolves these
    /// inconsistently across zones, so this resolves them explicitly:
    ///
    /// - A valid or overlap wall time maps to its **first** (earliest)
    ///   occurrence, which is the standard cron behavior and what both
    ///   policies want.
    /// - A gap wall time is handled per policy: `.shiftByTransition` keeps
    ///   Foundation's forward-shift; `.cronie` snaps it to the first valid
    ///   minute after the gap (the gap end).
    private func make(_ day: Date, hour: Int, minute: Int, second: Int) -> Date {
        let c = calendar.dateComponents([.year, .month, .day], from: day)
        let y = c.year!, mo = c.month!, d = c.day!
        let comps = DateComponents(year: y, month: mo, day: d, hour: hour, minute: minute, second: second)
        // The wall time expressed as if it were UTC, so we can subtract an
        // offset to get a candidate real instant.
        var utcCal = Calendar(identifier: .gregorian)
        utcCal.timeZone = TimeZone(identifier: "UTC")!
        let wallUTC = utcCal.date(from: comps)!
        // Distinct offsets in effect around this local date. A transition
        // happens at most once per day, so sampling across a full day
        // brackets both the pre- and post-transition offsets.
        var offsets = Set<Int>()
        for delta in [-12, -6, 0, 6, 12] {
            offsets.insert(timeZone.secondsFromGMT(for: wallUTC.addingTimeInterval(TimeInterval(delta * 3600))))
        }
        // A candidate instant is valid if the zone's offset there equals the
        // offset we subtracted. The earliest valid candidate is the first
        // occurrence of the wall time.
        var best: Date?
        for o in offsets {
            let candidate = wallUTC.addingTimeInterval(TimeInterval(-o))
            if timeZone.secondsFromGMT(for: candidate) == o {
                if best == nil || candidate < best! { best = candidate }
            }
        }
        if let first = best { return first }
        // No valid candidate: the wall time is in a gap.
        switch dstPolicy {
        case .shiftByTransition:
            return calendar.date(from: comps)!
        case .cronie:
            return gapEnd(year: y, month: mo, day: d, hour: hour, minute: minute, second: second)
        }
    }

    /// The first valid wall time at or after (hour, minute, second) on the
    /// given day, stepping forward second by second until the wall time
    /// round-trips. This is the gap end for a spring-forward.
    private func gapEnd(year: Int, month: Int, day: Int, hour: Int, minute: Int, second: Int) -> Date {
        var h = hour, m = minute, s = second
        for _ in 0..<14400 {
            let d = calendar.date(from: DateComponents(year: year, month: month, day: day,
                                                       hour: h, minute: m, second: s))!
            let rb = calendar.dateComponents([.hour, .minute, .second], from: d)
            if rb.hour == h && rb.minute == m && rb.second == s {
                return d
            }
            s += 1
            if s > 59 { s = 0; m += 1 }
            if m > 59 { m = 0; h += 1 }
            if h > 23 { break }
        }
        // Fallback (should not be reached for a real gap): Foundation's result.
        return calendar.date(from: DateComponents(year: year, month: month, day: day,
                                                  hour: hour, minute: minute, second: second))!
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
