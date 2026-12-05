import XCTest
import Foundation
import Cron

/// M5 description tests. Every expression the parser accepts gets a
/// plain-English description; these pin the phrasing for each field form and
/// combination, so a change to the describer that alters wording is caught.
final class DescriptionTests: XCTestCase {
    /// Parses and returns the description; fails if the expression does not
    /// parse.
    private func desc(_ raw: String, _ dialect: Dialect) throws -> String {
        try CronExpression(raw: raw, dialect: dialect).description
    }

    private func expect(_ raw: String, _ dialect: Dialect, _ want: String,
                        file: StaticString = #filePath, line: UInt = #line) {
        do {
            let got = try desc(raw, dialect)
            XCTAssertEqual(got, want, "for \(raw) as \(dialect)", file: file, line: line)
        } catch {
            XCTFail("did not parse \(raw) as \(dialect): \(error)", file: file, line: line)
        }
    }

    // MARK: - Macros

    func testMacros() {
        expect("@reboot", .vixie, "At system reboot")
        expect("@hourly", .vixie, "Every hour")
        expect("@daily", .vixie, "Every day at midnight")
        expect("@weekly", .vixie, "Every week at midnight")
        expect("@monthly", .vixie, "Every month at midnight")
        expect("@yearly", .vixie, "Every year at midnight")
    }

    // MARK: - Vixie time-of-day

    func testVixieTime() throws {
        // Every minute.
        expect("* * * * *", .vixie, "Every minute")
        // Fixed time.
        expect("0 9 * * *", .vixie, "At 09:00")
        expect("30 8 * * *", .vixie, "At 08:30")
        // Stepped minute, hour unrestricted.
        expect("*/15 * * * *", .vixie, "Every 15 minutes")
        expect("*/2 * * * *", .vixie, "Every 2 minutes")
        // Stepped minute with a start.
        expect("5/10 * * * *", .vixie, "Every 10 minutes starting at 05")
        // Stepped hour, minute bare star.
        expect("0 */3 * * *", .vixie, "Every 3 hours at minute 00")
        // Minute set within every hour.
        expect("0,30 * * * *", .vixie, "At minute 00, 30 of every hour")
        // Fixed minute, hour set.
        expect("30 9,17 * * *", .vixie, "At 30 past 09, 17")
    }

    // MARK: - Vixie day-of-month

    func testVixieDayOfMonth() throws {
        expect("0 0 1 * *", .vixie, "At 00:00 on day 1 of the month")
        expect("0 0 1,15 * *", .vixie, "At 00:00 on day 1, 15 of the month")
        expect("0 0 1-5 * *", .vixie, "At 00:00 on day 1 to 5 of the month")
    }

    // MARK: - Vixie day-of-week

    func testVixieDayOfWeek() throws {
        expect("0 0 * * 0", .vixie, "At 00:00 every Sunday")
        expect("0 9 * * 1-5", .vixie, "At 09:00 every Monday through Friday")
        expect("30 8 * * 1,3,5", .vixie, "At 08:30 every Monday, Wednesday, Friday")
        // 7 is normalized to 0 (Sunday) by the parser.
        expect("0 0 * * 7", .vixie, "At 00:00 every Sunday")
    }

    // MARK: - Vixie month

    func testVixieMonth() throws {
        expect("0 0 1 1 *", .vixie, "At 00:00 on day 1 of the month in January")
        expect("0 0 1 6-8 *", .vixie, "At 00:00 on day 1 of the month from June to August")
        expect("0 0 1 1,7 *", .vixie, "At 00:00 on day 1 of the month in January, July")
        // Month names.
        expect("0 0 1 JAN *", .vixie, "At 00:00 on day 1 of the month in January")
    }

    // MARK: - Vixie OR rule

    func testVixieOrRule() throws {
        // Both dom and dow restricted: a day matches if EITHER matches.
        expect("0 0 1 * 1", .vixie, "At 00:00 on day 1 of the month or every Monday")
        // Only dow restricted: no "or".
        expect("0 0 * * 1", .vixie, "At 00:00 every Monday")
        // Only dom restricted: no "or".
        expect("0 0 1 * *", .vixie, "At 00:00 on day 1 of the month")
    }

    // MARK: - Quartz time-of-day

    func testQuartzTime() throws {
        // Every second (a valid Quartz expression: dom `*`, dow `?`).
        expect("* * * * * ?", .quartz, "Every second")
        // Fixed time.
        expect("0 0 9 ? * *", .quartz, "At 09:00:00")
        expect("30 15 14 ? * *", .quartz, "At 14:15:30")
        // Stepped minute, hour unrestricted.
        expect("0 */15 * ? * *", .quartz, "Every 15 minutes")
        // Stepped minute within a contiguous hour range.
        expect("0 */15 8-17 ? * *", .quartz, "Every 15 minutes, between 08:00 and 17:59")
        // Fixed second and minute, a set of hours.
        expect("0 30 9,17 ? * *", .quartz, "At 09:30:00 every 09, 17")
    }

    // MARK: - Quartz day-of-week

    func testQuartzDayOfWeek() throws {
        expect("0 0 9 ? * MON-FRI", .quartz, "At 09:00:00 every Monday through Friday")
        expect("0 0 9 ? * MON,WED,FRI", .quartz, "At 09:00:00 every Monday, Wednesday, Friday")
        expect("0 0 9 ? * SUN", .quartz, "At 09:00:00 every Sunday")
    }

    // MARK: - Quartz day forms

    func testQuartzDayForms() throws {
        expect("0 0 9 L * ?", .quartz, "At 09:00:00 on the last day of the month")
        expect("0 0 9 L-3 * ?", .quartz, "At 09:00:00 on the 3 day(s) before the last day of the month")
        expect("0 0 9 15W * ?", .quartz, "At 09:00:00 on the nearest weekday to day 15 of the month")
        expect("0 0 9 LW * ?", .quartz, "At 09:00:00 on the last weekday of the month")
        expect("0 0 9 ? * 6L", .quartz, "At 09:00:00 on the last Friday of the month")
        expect("0 0 9 ? * 6#3", .quartz, "At 09:00:00 on the 3rd Friday of the month")
        expect("0 0 9 ? * 2#1", .quartz, "At 09:00:00 on the 1st Monday of the month")
    }

    // MARK: - Quartz year

    func testQuartzYear() throws {
        expect("0 0 9 ? * * 2026", .quartz, "At 09:00:00 in 2026")
        expect("0 0 9 ? * * 2026-2028", .quartz, "At 09:00:00 from 2026 to 2028")
        expect("0 0 9 ? * * 2026,2028", .quartz, "At 09:00:00 in 2026, 2028")
        // A bare `*` year says nothing.
        expect("0 0 9 ? * * *", .quartz, "At 09:00:00")
    }

    // MARK: - README samples (also tests)

    /// The README lists these sample outputs; keep them in sync.
    func testReadmeSamples() throws {
        expect("0 9 * * 1-5", .vixie, "At 09:00 every Monday through Friday")
        expect("*/15 * * * *", .vixie, "Every 15 minutes")
        expect("0 */15 8-17 ? * *", .quartz, "Every 15 minutes, between 08:00 and 17:59")
        expect("0 0 1 * *", .vixie, "At 00:00 on day 1 of the month")
        expect("0 0 9 ? * 6#3", .quartz, "At 09:00:00 on the 3rd Friday of the month")
        expect("@hourly", .vixie, "Every hour")
    }
}
