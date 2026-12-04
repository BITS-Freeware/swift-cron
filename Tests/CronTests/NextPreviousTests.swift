import XCTest
import Cron

/// M2 unit tests for next/previous and the upcoming sequence.
///
/// All times are naive wall-clock in UTC, matching the conformance harness.
final class NextPreviousTests: XCTestCase {
    private let utc = TimeZone(identifier: "UTC")!
    private let fmt: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")!
        f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        return f
    }()

    private func date(_ s: String) -> Date {
        fmt.date(from: s)!
    }

    private func str(_ d: Date) -> String {
        fmt.string(from: d)
    }

    private func parse(_ raw: String) throws -> CronExpression {
        try CronExpression(raw: raw, dialect: .vixie)
    }

    // MARK: - Basic next

    func testNextBasic() throws {
        let e = try parse("30 7 * * *")
        let got = try e.next(after: date("2018-03-05T00:00:00"), in: utc)
        XCTAssertEqual(str(got), "2018-03-05T07:30:00")
    }

    func testNextStrictlyAfter() throws {
        // next is strictly after: at exactly 07:30:00 the next is the next day.
        let e = try parse("30 7 * * *")
        let got = try e.next(after: date("2018-03-05T07:30:00"), in: utc)
        XCTAssertEqual(str(got), "2018-03-06T07:30:00")
    }

    func testNextMultipleHours() throws {
        let e = try parse("30 7,12,17 * * *")
        let got = try e.next(after: date("2018-03-05T12:30:50"), in: utc)
        XCTAssertEqual(str(got), "2018-03-05T17:30:00")
    }

    // MARK: - Basic previous

    func testPreviousBasic() throws {
        let e = try parse("30 7 * * *")
        let got = try e.previous(before: date("2018-03-05T12:00:00"), in: utc)
        XCTAssertEqual(str(got), "2018-03-05T07:30:00")
    }

    func testPreviousStrictlyBefore() throws {
        // previous is strictly before: at exactly 07:30:00 the previous is the prior day.
        let e = try parse("30 7 * * *")
        let got = try e.previous(before: date("2018-03-05T07:30:00"), in: utc)
        XCTAssertEqual(str(got), "2018-03-04T07:30:00")
    }

    func testPreviousSameMinuteWithSeconds() throws {
        // base 12:30:50, prev -> 12:30:00 (the base's own minute qualifies
        // because 12:30:00 < 12:30:50).
        let e = try parse("30 7,12,17 * * *")
        let got = try e.previous(before: date("2018-03-05T12:30:50"), in: utc)
        XCTAssertEqual(str(got), "2018-03-05T12:30:00")
    }

    // MARK: - Day-of-month / day-of-week OR rule

    func testDomOrDow() throws {
        // dom = 15, dow = Monday. A day matches if it is the 15th OR a Monday.
        let e = try parse("0 9 15 * 1")
        // 2018-03-05 is a Monday.
        let got = try e.next(after: date("2018-03-05T00:00:00"), in: utc)
        XCTAssertEqual(str(got), "2018-03-05T09:00:00")
    }

    func testDomOnly() throws {
        // dom restricted, dow bare star -> only the 15th matches.
        let e = try parse("0 9 15 * *")
        let got = try e.next(after: date("2018-03-01T00:00:00"), in: utc)
        XCTAssertEqual(str(got), "2018-03-15T09:00:00")
    }

    // MARK: - Fail fast on impossible dates

    func testImpossibleDateFailsFast() throws {
        // Feb 30 never exists. Must throw noMatchingTime, not loop.
        let e = try parse("0 0 30 2 *")
        XCTAssertThrowsError(try e.next(after: date("2018-01-01T00:00:00"), in: utc)) { error in
            guard case CronError.noMatchingTime = error else {
                return XCTFail("expected noMatchingTime, got \(error)")
            }
        }
    }

    func testImpossiblePreviousFailsFast() throws {
        let e = try parse("0 0 30 2 *")
        XCTAssertThrowsError(try e.previous(before: date("2018-12-31T00:00:00"), in: utc)) { error in
            guard case CronError.noMatchingTime = error else {
                return XCTFail("expected noMatchingTime, got \(error)")
            }
        }
    }

    // MARK: - Upcoming sequence

    func testUpcomingSequence() throws {
        let e = try parse("30 7,12,17 * * *")
        let after = date("2018-03-05T00:00:00")
        let times = Array(e.upcoming(after: after, in: utc, count: 4))
        XCTAssertEqual(times.map(str), [
            "2018-03-05T07:30:00",
            "2018-03-05T12:30:00",
            "2018-03-05T17:30:00",
            "2018-03-06T07:30:00",
        ])
    }

    func testUpcomingUnbounded() throws {
        let e = try parse("0 0 1 * *") // 00:00 on the 1st of each month
        let after = date("2018-01-01T00:00:00")
        let times = Array(e.upcoming(after: after, in: utc, count: 3))
        XCTAssertEqual(times.map(str), [
            "2018-02-01T00:00:00",
            "2018-03-01T00:00:00",
            "2018-04-01T00:00:00",
        ])
    }

    // MARK: - Time zone handling

    func testNextInNonUtcZone() throws {
        // 07:30 in America/New_York.
        let ny = TimeZone(identifier: "America/New_York")!
        let e = try parse("30 7 * * *")
        let got = try e.next(after: date("2018-03-05T00:00:00"), in: ny)
        // 2018-03-05T07:30:00 in NY is 2018-03-05T12:30:00 UTC (EDT, UTC-4).
        XCTAssertEqual(str(got), "2018-03-05T12:30:00")
    }
}
