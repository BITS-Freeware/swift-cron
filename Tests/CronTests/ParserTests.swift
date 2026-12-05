import XCTest
import Foundation
import Cron

/// M1 parsing tests. Every rule is quoted from an oracle in a comment:
/// POSIX crontab(5), cronie crontab(5), Quartz CronExpression docs.
final class ParserTests: XCTestCase {
    // MARK: - Helpers

    /// Parses and returns the field-based schedule; fails the test if the
    /// expression does not parse or is a macro.
    private func fields(_ raw: String, _ dialect: Dialect) throws -> Fields {
        let e = try CronExpression(raw: raw, dialect: dialect)
        guard case .fields(let f) = e.schedule else {
            throw HarnessError.notFields
        }
        return f
    }

    /// Asserts the expression throws invalidExpression with the given field
    /// index and character position.
    private func expectError(_ raw: String, _ dialect: Dialect,
                             field: Int, position: Int,
                             file: StaticString = #filePath,
                             line: UInt = #line) {
        do {
            _ = try CronExpression(raw: raw, dialect: dialect)
            XCTFail("expected error for \(raw) as \(dialect)", file: file, line: line)
        } catch CronError.invalidExpression(let f, let p, _) {
            XCTAssertEqual(f, field, "field", file: file, line: line)
            XCTAssertEqual(p, position, "position", file: file, line: line)
        } catch {
            XCTFail("wrong error for \(raw): \(error)", file: file, line: line)
        }
    }

    // MARK: - POSIX

    func testPosixBasic() throws {
        // crontab(5): minute hour day-of-month month day-of-week.
        let f = try fields("0 9 * * 1-5", .posix)
        XCTAssertEqual(f.minute.values, [0])
        XCTAssertEqual(f.hour.values, [9])
        XCTAssertTrue(f.dayOfMonth.isBareStar)
        XCTAssertTrue(f.month.isBareStar)
        XCTAssertEqual(f.dayOfWeek.values, [1, 2, 3, 4, 5])
        XCTAssertNil(f.second)
        XCTAssertNil(f.year)
    }

    func testPosixStepOnStar() throws {
        // crontab(5): "*/15" in the minute field.
        let f = try fields("*/15 * * * *", .posix)
        XCTAssertEqual(f.minute.values, [0, 15, 30, 45])
    }

    func testPosixSundayIsZeroOrSeven() throws {
        // crontab(5): "0 (or 7) Sunday".
        XCTAssertEqual(try fields("0 0 * * 0", .posix).dayOfWeek.values, [0])
        XCTAssertEqual(try fields("0 0 * * 7", .posix).dayOfWeek.values, [0])
        XCTAssertEqual(try fields("0 0 * * 0,7", .posix).dayOfWeek.values, [0])
    }

    func testPosixRejectsNames() {
        // crontab(5) has no month or weekday names (cronie crontab(5) does).
        expectError("0 9 * jan *", .posix, field: 3, position: 6)
        expectError("0 9 * * mon", .posix, field: 4, position: 8)
    }

    func testPosixRejectsStepOnSingleValue() {
        // crontab(5): a step follows a range or `*`, not a single value.
        expectError("5/15 * * * *", .posix, field: 0, position: 0)
    }

    func testPosixRejectsQuestionMark() {
        // crontab(5) has no `?`.
        expectError("* * * * ?", .posix, field: 4, position: 8)
    }

    func testPosixRejectsMacro() {
        // crontab(5) has no @macros (cronie crontab(5) does).
        expectError("@hourly", .posix, field: -1, position: 0)
    }

    // MARK: - Vixie

    func testVixieMonthNames() throws {
        // cronie crontab(5): "Names can also be used for the 'month' and
        // 'day of week' fields; use the first three letters of the
        // English names."
        XCTAssertEqual(try fields("0 9 * JAN *", .vixie).month.values, [1])
        XCTAssertEqual(try fields("0 9 * jan *", .vixie).month.values, [1])
        XCTAssertEqual(try fields("0 9 * Dec *", .vixie).month.values, [12])
        XCTAssertEqual(try fields("0 9 * MAR-APR *", .vixie).month.values, [3, 4])
        XCTAssertEqual(try fields("0 9 * JAN-MAR/2 *", .vixie).month.values, [1, 3])
    }

    func testVixieWeekdayNames() throws {
        // cronie crontab(5): weekday names, SUN=0 ... SAT=6.
        XCTAssertEqual(try fields("0 9 * * MON", .vixie).dayOfWeek.values, [1])
        XCTAssertEqual(try fields("0 9 * * SUN", .vixie).dayOfWeek.values, [0])
        XCTAssertEqual(try fields("0 9 * * SAT", .vixie).dayOfWeek.values, [6])
        XCTAssertEqual(try fields("0 9 * * MON-FRI", .vixie).dayOfWeek.values, [1, 2, 3, 4, 5])
    }

    func testVixieStepOnSingleValue() throws {
        // cronie crontab(5): "step values can be used in conjunction with
        // ranges" and "steps are also permitted after an asterisk"; a step
        // after a single value means "from that value to the max".
        let f = try fields("5/15 * * * *", .vixie)
        XCTAssertEqual(f.minute.values, [5, 20, 35, 50])
    }

    func testVixieMacros() throws {
        // cronie crontab(5): @reboot, @yearly, @monthly, @weekly, @daily,
        // @hourly. @midnight and @annually are accepted aliases.
        for (raw, macro) in [
            ("@reboot", Macro.reboot), ("@hourly", Macro.hourly),
            ("@daily", Macro.daily), ("@midnight", Macro.daily),
            ("@weekly", Macro.weekly), ("@monthly", Macro.monthly),
            ("@yearly", Macro.yearly), ("@annually", Macro.yearly),
        ] {
            let e = try! CronExpression(raw: raw, dialect: .vixie)
            XCTAssertEqual(e.schedule, .macro(macro), raw)
        }
    }

    func testVixieMacrosRejectedInOtherDialects() {
        expectError("@hourly", .posix, field: -1, position: 0)
        expectError("@hourly", .quartz, field: -1, position: 0)
    }

    func testVixieSundayIsZeroOrSeven() throws {
        XCTAssertEqual(try fields("0 0 * * 7", .vixie).dayOfWeek.values, [0])
        XCTAssertEqual(try fields("0 0 * * 5-7", .vixie).dayOfWeek.values, [0, 5, 6])
    }

    func testVixieBareStarFlags() throws {
        // cronie crontab(5) OR rule: a field is restricted iff it is not a
        // bare `*`. `*/2`, `1-5`, `1,15` are all restricted. (dom is field 2.)
        let both = try fields("* * 1,15 * 1", .vixie)
        XCTAssertFalse(both.dayOfMonth.isBareStar)
        XCTAssertFalse(both.dayOfWeek.isBareStar)
        let starDom = try fields("* * * * 1", .vixie)
        XCTAssertTrue(starDom.dayOfMonth.isBareStar)
        let starStep = try fields("* * */2 * *", .vixie)
        XCTAssertFalse(starStep.dayOfMonth.isBareStar)
        let starRange = try fields("* * 1-5 * *", .vixie)
        XCTAssertFalse(starRange.dayOfMonth.isBareStar)
    }

    func testVixieFieldCount() {
        expectError("0 9 * *", .vixie, field: -1, position: 0)
        expectError("0 9 * * * *", .vixie, field: -1, position: 0)
    }

    func testVixieRejectsQuestionMark() {
        expectError("* * * * ?", .vixie, field: 4, position: 8)
    }

    // MARK: - Shared field rules (all dialects)

    func testOutOfRangeValues() {
        // crontab(5): minute 0-59, hour 0-23, dom 1-31, month 1-12, dow 0-7.
        expectError("60 * * * *", .vixie, field: 0, position: 0)
        expectError("* 24 * * *", .vixie, field: 1, position: 2)
        expectError("* * 0 * *", .vixie, field: 2, position: 4)
        expectError("* * 32 * *", .vixie, field: 2, position: 4)
        expectError("* * * 13 *", .vixie, field: 3, position: 6)
        expectError("* * * * 8", .vixie, field: 4, position: 8)
    }

    func testReversedRange() {
        // A range whose start is greater than its end is invalid.
        expectError("5-1 * * * *", .vixie, field: 0, position: 0)
        expectError("* * * DEC-JAN *", .vixie, field: 3, position: 6)
    }

    func testEmptyListElement() {
        expectError("1,,2 * * * *", .vixie, field: 0, position: 0)
        expectError("* * * * ,", .vixie, field: 4, position: 8)
    }

    func testInvalidStep() {
        expectError("*/0 * * * *", .vixie, field: 0, position: 0)
        expectError("*/x * * * *", .vixie, field: 0, position: 0)
    }

    func testInvalidValue() {
        expectError("a * * * *", .vixie, field: 0, position: 0)
        expectError("* * * * xyz", .vixie, field: 4, position: 8)
    }

    func testErrorPositionIsFieldStart() throws {
        // The error names the character position where the field starts.
        // "0 9 * * 1-5": fields start at 0, 2, 4, 6, 8.
        expectError("0 9 32 * *", .vixie, field: 2, position: 4)
        expectError("0 9 * 13 *", .vixie, field: 3, position: 6)
        expectError("0 9 * * 8", .vixie, field: 4, position: 8)
    }

    // MARK: - Quartz

    func testQuartzSixFields() throws {
        // Quartz docs: six fields (second minute hour day-of-month month
        // day-of-week) or seven with a year.
        let f = try fields("0 0 12 ? * MON", .quartz)
        XCTAssertEqual(f.second?.values, [0])
        XCTAssertEqual(f.minute.values, [0])
        XCTAssertEqual(f.hour.values, [12])
        XCTAssertTrue(f.dayOfMonth.isQuestion)
        XCTAssertTrue(f.month.isBareStar)
        XCTAssertEqual(f.dayOfWeek.values, [2])
        XCTAssertNil(f.year)
    }

    func testQuartzSevenFieldsWithYear() throws {
        let f = try fields("0 0 12 ? * MON 2026", .quartz)
        XCTAssertEqual(f.year?.values, [2026])
    }

    func testQuartzFieldCount() {
        expectError("0 0 12 * MON", .quartz, field: -1, position: 0)
        expectError("0 0 12 ? * MON 2026 1", .quartz, field: -1, position: 0)
    }

    func testQuartzQuestionMarkRule() {
        // Quartz docs: "It is not possible to have both the day-of-month and
        // day-of-week fields set to a specific value. You must use '?' in
        // one of these fields."
        expectError("0 0 12 1 * MON", .quartz, field: 3, position: 7) // neither ?
        expectError("0 0 12 ? * ?", .quartz, field: 3, position: 7) // both ?
    }

    func testQuartzQuestionMarkOnlyInDomDow() {
        expectError("? 0 12 ? * MON", .quartz, field: 0, position: 0)
        expectError("0 ? 12 ? * MON", .quartz, field: 1, position: 2)
        expectError("0 0 ? ? * MON", .quartz, field: 2, position: 4)
    }

    func testQuartzWeekdayNumbering() throws {
        // Quartz docs: day-of-week 1-7, "1 or 7 = Sunday"; names SUN=1 ...
        // SAT=7. No normalization in M1 (decision 0003).
        XCTAssertEqual(try fields("0 0 12 ? * SUN", .quartz).dayOfWeek.values, [1])
        XCTAssertEqual(try fields("0 0 12 ? * 7", .quartz).dayOfWeek.values, [7])
        XCTAssertEqual(try fields("0 0 12 ? * 1-7", .quartz).dayOfWeek.values, [1, 2, 3, 4, 5, 6, 7])
    }

    func testQuartzYearRange() {
        // Quartz docs: year 1970-2199.
        expectError("0 0 12 ? * MON 1969", .quartz, field: 6, position: 15)
        expectError("0 0 12 ? * MON 2200", .quartz, field: 6, position: 15)
    }

    func testQuartzSecondsAndSteps() throws {
        let f = try fields("0/15 * * ? * MON", .quartz)
        XCTAssertEqual(f.second?.values, [0, 15, 30, 45])
    }

    func testQuartzDayForms() throws {
        // `L` in day-of-month.
        XCTAssertEqual(try fields("0 0 0 L * ?", .quartz).dayOfMonth.dayForm, .lastDay)
        // `L-3` in day-of-month.
        XCTAssertEqual(try fields("0 0 0 L-3 * ?", .quartz).dayOfMonth.dayForm, .lastDayMinus(3))
        // `15W` in day-of-month.
        XCTAssertEqual(try fields("0 0 0 15W * ?", .quartz).dayOfMonth.dayForm, .nearestWeekday(15))
        // `LW` in day-of-month.
        XCTAssertEqual(try fields("0 0 0 LW * ?", .quartz).dayOfMonth.dayForm, .lastWeekdayOfMonth)
        // `6#3` in day-of-week.
        XCTAssertEqual(try fields("0 0 0 ? * 6#3", .quartz).dayOfWeek.dayForm,
                       .nthWeekday(weekday: 6, n: 3))
        // `6L` in day-of-week.
        XCTAssertEqual(try fields("0 0 0 ? * 6L", .quartz).dayOfWeek.dayForm, .lastWeekday(6))
    }

    func testQuartzDayFormErrors() {
        // `L` is not a valid day-of-week form (only `nL` / `n#n` are).
        expectError("0 0 0 ? * L", .quartz, field: 5, position: 10)
        // `#` needs a weekday and an ordinal.
        expectError("0 0 0 ? * 6#", .quartz, field: 5, position: 10)
        // `W` needs a day number.
        expectError("0 0 0 W * ?", .quartz, field: 3, position: 6)
    }
}

private enum HarnessError: Error {
    case notFields
}
