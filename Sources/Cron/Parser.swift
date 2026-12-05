import Foundation

/// Parses cron expressions. Dialects are explicit options, never guessed.
enum Parser {
    /// Parses `raw` as the given dialect. Throws `CronError.invalidExpression`
    /// with the field index and character position on the first problem.
    static func parse(_ raw: String, dialect: Dialect) throws -> Schedule {
        // Vixie macros: @reboot, @hourly, @daily, @weekly, @monthly, @yearly.
        // POSIX and Quartz have no macros (cronie crontab(5); Quartz docs).
        if dialect == .vixie, let macro = parseMacro(raw) {
            return .macro(macro)
        }

        let fields = splitFields(raw)
        let specs = fieldSpecs(dialect)
        // Quartz takes six or seven fields (year is optional); the others
        // take exactly five.
        let allowedCounts: Set<Int> = dialect == .quartz ? [6, 7] : [specs.count]
        guard allowedCounts.contains(fields.count) else {
            let want = dialect == .quartz ? "6 or 7" : "\(specs.count)"
            throw CronError.invalidExpression(
                field: -1, position: 0,
                reason: "expected \(want) fields, found \(fields.count)")
        }

        var parsed: [ParsedField] = []
        for (i, field) in fields.enumerated() {
            let spec = specs[i]
            let pf = try parseField(field.text, spec: spec, dialect: dialect,
                                    position: field.startOffset)
            parsed.append(pf)
        }

        let f = Fields(
            second: dialect == .quartz ? parsed[0] : nil,
            minute: parsed[dialect == .quartz ? 1 : 0],
            hour: parsed[dialect == .quartz ? 2 : 1],
            dayOfMonth: parsed[dialect == .quartz ? 3 : 2],
            month: parsed[dialect == .quartz ? 4 : 3],
            dayOfWeek: parsed[dialect == .quartz ? 5 : 4],
            year: dialect == .quartz && fields.count == 7 ? parsed[6] : nil
        )

        try validateDialect(f, dialect: dialect, domPosition: fields[3].startOffset)
        return .fields(f)
    }

    // MARK: - Macros

    private static func parseMacro(_ raw: String) -> Macro? {
        let t = raw.trimmingCharacters(in: .whitespaces)
        guard t.hasPrefix("@") else { return nil }
        switch t.lowercased() {
        case "@reboot": return .reboot
        case "@hourly": return .hourly
        case "@daily", "@midnight": return .daily
        case "@weekly": return .weekly
        case "@monthly": return .monthly
        case "@yearly", "@annually": return .yearly
        default: return nil
        }
    }

    // MARK: - Field splitting

    /// Splits the raw expression into fields, recording each field's start
    /// offset in the raw string.
    private static func splitFields(_ raw: String) -> [(text: String, startOffset: Int)] {
        let chars = Array(raw)
        var fields: [(String, Int)] = []
        var current: [Character] = []
        var fieldStart = 0
        var inField = false
        for (i, c) in chars.enumerated() {
            if c.isWhitespace {
                if inField {
                    fields.append((String(current), fieldStart))
                    current = []
                    inField = false
                }
            } else {
                if !inField {
                    fieldStart = i
                    inField = true
                }
                current.append(c)
            }
        }
        if inField {
            fields.append((String(current), fieldStart))
        }
        return fields.map { (text: $0.0, startOffset: $0.1) }
    }

    // MARK: - Field specs

    private static let monthNames: [String: Int] = [
        "jan": 1, "feb": 2, "mar": 3, "apr": 4, "may": 5, "jun": 6,
        "jul": 7, "aug": 8, "sep": 9, "oct": 10, "nov": 11, "dec": 12
    ]

    /// Vixie/POSIX day-of-week names: SUN=0 ... SAT=6.
    private static let vixieDowNames: [String: Int] = [
        "sun": 0, "mon": 1, "tue": 2, "wed": 3, "thu": 4, "fri": 5, "sat": 6
    ]

    /// Quartz day-of-week names: SUN=1 ... SAT=7.
    private static let quartzDowNames: [String: Int] = [
        "sun": 1, "mon": 2, "tue": 3, "wed": 4, "thu": 5, "fri": 6, "sat": 7
    ]

    private static func fieldSpecs(_ dialect: Dialect) -> [FieldSpec] {
        switch dialect {
        case .posix:
            return [
                FieldSpec(name: "minute", index: 0, min: 0, max: 59, names: [:], allowsQuestion: false, allowsValueStep: false),
                FieldSpec(name: "hour", index: 1, min: 0, max: 23, names: [:], allowsQuestion: false, allowsValueStep: false),
                FieldSpec(name: "day-of-month", index: 2, min: 1, max: 31, names: [:], allowsQuestion: false, allowsValueStep: false),
                FieldSpec(name: "month", index: 3, min: 1, max: 12, names: [:], allowsQuestion: false, allowsValueStep: false),
                FieldSpec(name: "day-of-week", index: 4, min: 0, max: 7, names: [:], allowsQuestion: false, allowsValueStep: false)
            ]
        case .vixie:
            return [
                FieldSpec(name: "minute", index: 0, min: 0, max: 59, names: [:], allowsQuestion: false, allowsValueStep: true),
                FieldSpec(name: "hour", index: 1, min: 0, max: 23, names: [:], allowsQuestion: false, allowsValueStep: true),
                FieldSpec(name: "day-of-month", index: 2, min: 1, max: 31, names: [:], allowsQuestion: false, allowsValueStep: true),
                FieldSpec(name: "month", index: 3, min: 1, max: 12, names: monthNames, allowsQuestion: false, allowsValueStep: true),
                FieldSpec(name: "day-of-week", index: 4, min: 0, max: 7, names: vixieDowNames, allowsQuestion: false, allowsValueStep: true)
            ]
        case .quartz:
            return [
                FieldSpec(name: "second", index: 0, min: 0, max: 59, names: [:], allowsQuestion: false, allowsValueStep: true),
                FieldSpec(name: "minute", index: 1, min: 0, max: 59, names: [:], allowsQuestion: false, allowsValueStep: true),
                FieldSpec(name: "hour", index: 2, min: 0, max: 23, names: [:], allowsQuestion: false, allowsValueStep: true),
                FieldSpec(name: "day-of-month", index: 3, min: 1, max: 31, names: [:], allowsQuestion: true, allowsValueStep: true),
                FieldSpec(name: "month", index: 4, min: 1, max: 12, names: monthNames, allowsQuestion: false, allowsValueStep: true),
                FieldSpec(name: "day-of-week", index: 5, min: 1, max: 7, names: quartzDowNames, allowsQuestion: true, allowsValueStep: true),
                FieldSpec(name: "year", index: 6, min: 1970, max: 2199, names: [:], allowsQuestion: false, allowsValueStep: true)
            ]
        }
    }

    // MARK: - Field parsing

    private static func parseField(_ text: String, spec: FieldSpec,
                                   dialect: Dialect, position: Int) throws -> ParsedField {
        // A bare `?` (Quartz dom/dow only).
        if text == "?" {
            guard spec.allowsQuestion else {
                throw CronError.invalidExpression(
                    field: spec.index, position: position,
                    reason: "? is not allowed in the \(spec.name) field")
            }
            return ParsedField(values: [], isBareStar: false, isQuestion: true)
        }

        // Quartz day forms (`L`, `W`, `#`) are standalone: the whole field is
        // one of them. They are recognized before generic value parsing.
        if dialect == .quartz,
           let form = try parseQuartzDayForm(text, spec: spec, position: position) {
            return ParsedField(values: [], isBareStar: false, isQuestion: false,
                               dayForm: form)
        }

        var values = Set<Int>()
        // The Vixie OR rule treats a field as "unrestricted" only if the whole
        // field is literally `*`. `*/2`, `1-5`, `1,15` are all restricted.
        let isBareStar = (text == "*")
        for item in text.split(separator: ",", omittingEmptySubsequences: false) {
            let s = String(item)
            if s.isEmpty {
                throw CronError.invalidExpression(
                    field: spec.index, position: position,
                    reason: "empty list element in \(spec.name) field")
            }
            if s == "*" {
                values.formUnion(spec.min...spec.max)
                continue
            }
            try parseItem(s, spec: spec, dialect: dialect, position: position,
                          into: &values)
        }
        // Vixie/POSIX: normalize dow 7 to 0 (both mean Sunday).
        if spec.name == "day-of-week" && dialect != .quartz {
            if values.contains(7) {
                values.remove(7)
                values.insert(0)
            }
        }
        return ParsedField(values: values, isBareStar: isBareStar, isQuestion: false)
    }

    /// Recognizes a Quartz day form in a whole field, or nil if the field is
    /// not a day form (in which case the caller falls through to generic
    /// value parsing). `spec` identifies which field (day-of-month or
    /// day-of-week). Throws if the field has a day-form shape but an invalid
    /// value.
    private static func parseQuartzDayForm(_ text: String, spec: FieldSpec,
                                           position: Int) throws -> DayForm? {
        switch spec.name {
        case "day-of-month":
            // `L` — last day of the month.
            if text == "L" || text == "l" {
                return .lastDay
            }
            // `L-n` — n days before the last day of the month.
            if text.hasPrefix("L-") || text.hasPrefix("l-") {
                let nStr = String(text.dropFirst(2))
                guard let n = Int(nStr), n >= 0, n <= 30 else {
                    throw CronError.invalidExpression(
                        field: spec.index, position: position,
                        reason: "invalid day form '\(text)' in \(spec.name) field")
                }
                return .lastDayMinus(n)
            }
            // `LW` — the last weekday (Monday–Friday) of the month.
            if text == "LW" || text == "lw" {
                return .lastWeekdayOfMonth
            }
            // `nW` — the nearest weekday to day n of the month.
            if text.hasSuffix("W") || text.hasSuffix("w") {
                let nStr = String(text.dropLast())
                guard let n = Int(nStr), n >= 1, n <= 31 else {
                    throw CronError.invalidExpression(
                        field: spec.index, position: position,
                        reason: "invalid day form '\(text)' in \(spec.name) field")
                }
                return .nearestWeekday(n)
            }
            return nil
        case "day-of-week":
            // `x#n` — the nth occurrence of weekday x in the month.
            if let hash = text.firstIndex(of: "#") {
                let xStr = String(text[text.startIndex..<hash])
                let nStr = String(text[text.index(after: hash)...])
                guard let x = quartzDowValue(xStr),
                      let n = Int(nStr), n >= 1, n <= 5 else {
                    throw CronError.invalidExpression(
                        field: spec.index, position: position,
                        reason: "invalid day form '\(text)' in \(spec.name) field")
                }
                return .nthWeekday(weekday: x, n: n)
            }
            // `xL` — the last occurrence of weekday x in the month.
            if text.hasSuffix("L") || text.hasSuffix("l") {
                let xStr = String(text.dropLast())
                guard let x = quartzDowValue(xStr) else {
                    throw CronError.invalidExpression(
                        field: spec.index, position: position,
                        reason: "invalid day form '\(text)' in \(spec.name) field")
                }
                return .lastWeekday(x)
            }
            return nil
        default:
            return nil
        }
    }

    /// Resolves a Quartz day-of-week value (1 = Sunday … 7 = Saturday) from a
    /// number or name, or nil if it is not a valid Quartz weekday.
    private static func quartzDowValue(_ s: String) -> Int? {
        if let n = Int(s), n >= 1, n <= 7 {
            return n
        }
        return quartzDowNames[s.lowercased()]
    }

    /// Parses one comma-list item: `*`, a value, a range, or a step form.
    private static func parseItem(_ s: String, spec: FieldSpec, dialect: Dialect,
                                  position: Int, into values: inout Set<Int>) throws {
        // Split off a step, if any.
        var base = s
        var step: Int? = nil
        if let slash = s.firstIndex(of: "/") {
            base = String(s[s.startIndex..<slash])
            let stepStr = String(s[s.index(after: slash)...])
            guard let st = Int(stepStr), st > 0 else {
                throw CronError.invalidExpression(
                    field: spec.index, position: position,
                    reason: "invalid step '\(stepStr)' in \(spec.name) field")
            }
            step = st
        }

        if base == "*" {
            let lo = spec.min, hi = spec.max
            if let st = step {
                var v = lo
                while v <= hi { values.insert(v); v += st }
            } else {
                values.formUnion(lo...hi)
            }
            return
        }

        if let dash = base.firstIndex(of: "-") {
            // A range a-b.
            let aStr = String(base[base.startIndex..<dash])
            let bStr = String(base[base.index(after: dash)...])
            let a = try resolveValue(aStr, spec: spec, position: position)
            let b = try resolveValue(bStr, spec: spec, position: position)
            guard a <= b else {
                throw CronError.invalidExpression(
                    field: spec.index, position: position,
                    reason: "range start \(a) is greater than end \(b) in \(spec.name) field")
            }
            if let st = step {
                var v = a
                while v <= b { values.insert(v); v += st }
            } else {
                values.formUnion(a...b)
            }
            return
        }

        // A single value, optionally with a step.
        let v = try resolveValue(base, spec: spec, position: position)
        if let st = step {
            guard spec.allowsValueStep else {
                throw CronError.invalidExpression(
                    field: spec.index, position: position,
                    reason: "a step on a single value is not allowed in the \(spec.name) field")
            }
            var x = v
            while x <= spec.max { values.insert(x); x += st }
        } else {
            values.insert(v)
        }
    }

    /// Resolves a single value (number or name) to an Int, validating range.
    private static func resolveValue(_ s: String, spec: FieldSpec,
                                     position: Int) throws -> Int {
        let lower = s.lowercased()
        if let n = Int(s) {
            guard n >= spec.min && n <= spec.max else {
                throw CronError.invalidExpression(
                    field: spec.index, position: position,
                    reason: "value \(n) is out of range \(spec.min)-\(spec.max) in \(spec.name) field")
            }
            return n
        }
        if let name = spec.names[lower] {
            return name
        }
        throw CronError.invalidExpression(
            field: spec.index, position: position,
            reason: "invalid value '\(s)' in \(spec.name) field")
    }

    // MARK: - Dialect validation

    private static func validateDialect(_ f: Fields, dialect: Dialect,
                                        domPosition: Int) throws {
        switch dialect {
        case .quartz:
            // Exactly one of dom/dow must be `?`. The other field holds a
            // plain value or a day form (`L`, `W`, `#`).
            let domQ = f.dayOfMonth.isQuestion
            let dowQ = f.dayOfWeek.isQuestion
            guard domQ != dowQ else {
                throw CronError.invalidExpression(
                    field: 3, position: domPosition,
                    reason: "exactly one of day-of-month and day-of-week must be '?'")
            }
        case .posix, .vixie:
            break
        }
    }
}
