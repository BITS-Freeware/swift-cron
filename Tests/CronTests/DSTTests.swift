import XCTest
@testable import Cron

/// M3: daylight saving time.
///
/// 2026 transition instants (verified against Foundation):
/// - America/New_York: spring 2026-03-08 02:00 EST -> 03:00 EDT (gap 02:00-02:59);
///   fall 2026-11-01 02:00 EDT -> 01:00 EST (overlap 01:00-01:59).
/// - Europe/London: spring 2026-03-29 01:00 GMT -> 02:00 BST (gap 01:00-01:59);
///   fall 2026-10-25 02:00 BST -> 01:00 GMT (overlap 01:00-01:59).
/// - Australia/Lord_Howe: spring 2026-10-04 02:00 LHST -> 02:30 LHDT (gap 02:00-02:29);
///   fall 2026-04-05 02:00 LHDT -> 01:30 LHST (overlap 01:30-01:59).
///
/// These examples are the same ones documented in `docs/DST.md`.
final class DSTTests: XCTestCase {
    private let ny = TimeZone(identifier: "America/New_York")!
    private let london = TimeZone(identifier: "Europe/London")!
    private let lordHowe = TimeZone(identifier: "Australia/Lord_Howe")!
    private let utc = TimeZone(identifier: "UTC")!

    private func utcDate(_ y: Int, _ mo: Int, _ d: Int, _ h: Int, _ mi: Int) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = utc
        return cal.date(from: DateComponents(year: y, month: mo, day: d, hour: h, minute: mi))!
    }

    private func wall(_ tz: TimeZone, _ y: Int, _ mo: Int, _ d: Int, _ h: Int, _ mi: Int) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        return cal.date(from: DateComponents(year: y, month: mo, day: d, hour: h, minute: mi))!
    }

    // MARK: - Spring-forward gap

    /// A 02:30 job in New York on the spring-forward day. The wall time 02:30
    /// does not exist. cronie runs it at the gap end (03:00 EDT);
    /// shiftByTransition runs it at the shifted time (03:30 EDT).
    func testSpringGapNewYork() throws {
        let expr = try CronExpression(raw: "30 2 * * *", dialect: .vixie)
        let after = wall(ny, 2026, 3, 7, 12, 0)
        // cronie: gap end 03:00 EDT = 07:00 UTC.
        let cronie = try expr.next(after: after, in: ny, dstPolicy: .cronie)
        XCTAssertEqual(cronie, utcDate(2026, 3, 8, 7, 0))
        // shiftByTransition: 02:30 -> 03:30 EDT = 07:30 UTC.
        let shift = try expr.next(after: after, in: ny, dstPolicy: .shiftByTransition)
        XCTAssertEqual(shift, utcDate(2026, 3, 8, 7, 30))
    }

    /// A 01:30 job in London on the spring-forward day. The wall time 01:30
    /// does not exist (the gap is 01:00-01:59 GMT). cronie runs it at the gap
    /// end (02:00 BST = 01:00 UTC); shiftByTransition runs it at 02:30 BST =
    /// 01:30 UTC.
    func testSpringGapLondon() throws {
        let expr = try CronExpression(raw: "30 1 * * *", dialect: .vixie)
        let after = wall(london, 2026, 3, 28, 12, 0)
        let cronie = try expr.next(after: after, in: london, dstPolicy: .cronie)
        XCTAssertEqual(cronie, utcDate(2026, 3, 29, 1, 0))
        let shift = try expr.next(after: after, in: london, dstPolicy: .shiftByTransition)
        XCTAssertEqual(shift, utcDate(2026, 3, 29, 1, 30))
    }

    /// A 02:15 job in Lord Howe on the spring-forward day (a 30-minute gap).
    /// The wall time 02:15 does not exist. cronie runs it at the gap end
    /// (02:30 LHDT = 15:30 UTC on Oct 3); shiftByTransition runs it at
    /// 02:45 LHDT = 15:45 UTC.
    func testSpringGapLordHowe() throws {
        let expr = try CronExpression(raw: "15 2 * * *", dialect: .vixie)
        let after = wall(lordHowe, 2026, 10, 3, 12, 0)
        let cronie = try expr.next(after: after, in: lordHowe, dstPolicy: .cronie)
        XCTAssertEqual(cronie, utcDate(2026, 10, 3, 15, 30))
        let shift = try expr.next(after: after, in: lordHowe, dstPolicy: .shiftByTransition)
        XCTAssertEqual(shift, utcDate(2026, 10, 3, 15, 45))
    }

    // MARK: - Fall-back overlap

    /// A 01:30 job in New York on the fall-back day. The wall time 01:30
    /// occurs twice. Both policies run it once, at the first occurrence
    /// (01:30 EDT = 05:30 UTC).
    func testFallOverlapNewYork() throws {
        let expr = try CronExpression(raw: "30 1 * * *", dialect: .vixie)
        let after = wall(ny, 2026, 10, 31, 12, 0)
        let cronie = try expr.next(after: after, in: ny, dstPolicy: .cronie)
        XCTAssertEqual(cronie, utcDate(2026, 11, 1, 5, 30))
        let shift = try expr.next(after: after, in: ny, dstPolicy: .shiftByTransition)
        XCTAssertEqual(shift, utcDate(2026, 11, 1, 5, 30))
    }

    /// A 01:45 job in Lord Howe on the fall-back day. The wall time 01:45
    /// occurs twice (the overlap 01:30-01:59). Both policies run it once, at
    /// the first occurrence (01:45 LHDT = 14:45 UTC on Apr 4).
    func testFallOverlapLordHowe() throws {
        let expr = try CronExpression(raw: "45 1 * * *", dialect: .vixie)
        let after = wall(lordHowe, 2026, 4, 4, 12, 0)
        let cronie = try expr.next(after: after, in: lordHowe, dstPolicy: .cronie)
        XCTAssertEqual(cronie, utcDate(2026, 4, 4, 14, 45))
        let shift = try expr.next(after: after, in: lordHowe, dstPolicy: .shiftByTransition)
        XCTAssertEqual(shift, utcDate(2026, 4, 4, 14, 45))
    }

    // MARK: - No-DST zone

    /// A 02:30 job in UTC (no DST). The wall time round-trips and runs at
    /// 02:30 UTC.
    func testNoDST() throws {
        let expr = try CronExpression(raw: "30 2 * * *", dialect: .vixie)
        let after = utcDate(2026, 1, 1, 0, 0)
        let cronie = try expr.next(after: after, in: utc, dstPolicy: .cronie)
        XCTAssertEqual(cronie, utcDate(2026, 1, 1, 2, 30))
        let shift = try expr.next(after: after, in: utc, dstPolicy: .shiftByTransition)
        XCTAssertEqual(shift, utcDate(2026, 1, 1, 2, 30))
    }

    // MARK: - A job not in the gap is unaffected

    /// A 04:00 job in New York on the spring-forward day. 04:00 EDT exists,
    /// so the job runs at 04:00 EDT = 08:00 UTC under both policies.
    func testOutsideGapUnaffected() throws {
        let expr = try CronExpression(raw: "0 4 * * *", dialect: .vixie)
        let after = wall(ny, 2026, 3, 7, 12, 0)
        let cronie = try expr.next(after: after, in: ny, dstPolicy: .cronie)
        XCTAssertEqual(cronie, utcDate(2026, 3, 8, 8, 0))
        let shift = try expr.next(after: after, in: ny, dstPolicy: .shiftByTransition)
        XCTAssertEqual(shift, utcDate(2026, 3, 8, 8, 0))
    }

    // MARK: - previous() across a transition

    /// previous() for a 02:30 New York job, before 04:00 EDT on the
    /// spring-forward day. The matching wall time 02:30 is in the gap; cronie
    /// resolves it to the gap end (03:00 EDT = 07:00 UTC), which is before
    /// 04:00 EDT.
    func testPreviousAcrossSpringGap() throws {
        let expr = try CronExpression(raw: "30 2 * * *", dialect: .vixie)
        let before = wall(ny, 2026, 3, 8, 4, 0)
        let cronie = try expr.previous(before: before, in: ny, dstPolicy: .cronie)
        XCTAssertEqual(cronie, utcDate(2026, 3, 8, 7, 0))
    }

    // MARK: - Upcoming across a transition

    /// Upcoming 02:30 New York times across the spring-forward day: the gap
    /// day yields the gap end (03:00 EDT) once, then the following days' 02:30.
    func testUpcomingAcrossSpringGap() throws {
        let expr = try CronExpression(raw: "30 2 * * *", dialect: .vixie)
        let after = wall(ny, 2026, 3, 7, 12, 0)
        let times = Array(expr.upcoming(after: after, in: ny, dstPolicy: .cronie, count: 3))
        XCTAssertEqual(times.count, 3)
        // 2026-03-08 gap end 03:00 EDT = 07:00 UTC.
        XCTAssertEqual(times[0], utcDate(2026, 3, 8, 7, 0))
        // 2026-03-09 02:30 EDT = 06:30 UTC.
        XCTAssertEqual(times[1], utcDate(2026, 3, 9, 6, 30))
        // 2026-03-10 02:30 EDT = 06:30 UTC.
        XCTAssertEqual(times[2], utcDate(2026, 3, 10, 6, 30))
    }
}
