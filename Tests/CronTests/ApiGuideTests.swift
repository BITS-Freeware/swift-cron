import XCTest
import Foundation
@testable import Cron

/// Pins the API-guide examples in the README so the docs and the library
/// can't drift apart. The next/previous values are computed from a fixed
/// reference date (2026-01-06T00:00:00Z, a Tuesday) in UTC, so they are
/// deterministic.
final class ApiGuideTests: XCTestCase {
    private let tz = TimeZone(identifier: "UTC")!
    private let ref = Date(timeIntervalSince1970: 1_767_657_600) // 2026-01-06T00:00:00Z

    private func iso(_ d: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss'Z'"
        f.timeZone = tz
        return f.string(from: d)
    }

    func testReadmeNextPrevious() throws {
        let expr = try CronExpression(raw: "0 9 * * 1-5", dialect: .vixie)
        let next = try expr.next(after: ref, in: tz)
        let prev = try expr.previous(before: ref, in: tz)
        XCTAssertEqual(iso(next), "2026-01-06T09:00:00Z")
        XCTAssertEqual(iso(prev), "2026-01-05T09:00:00Z")
    }

    func testReadmeUpcoming() throws {
        let expr = try CronExpression(raw: "0 9 * * 1-5", dialect: .vixie)
        let three = Array(expr.upcoming(after: ref, in: tz, count: 3))
        XCTAssertEqual(three.map(iso), [
            "2026-01-06T09:00:00Z",
            "2026-01-07T09:00:00Z",
            "2026-01-08T09:00:00Z",
        ])
    }

    func testReadmeErrorExample() {
        do {
            _ = try CronExpression(raw: "61 * * * *", dialect: .vixie)
            XCTFail("expected invalidExpression")
        } catch CronError.invalidExpression(let field, let position, let reason) {
            XCTAssertEqual(field, 0)
            XCTAssertEqual(position, 0)
            XCTAssertEqual(reason, "value 61 is out of range 0-59 in minute field")
        } catch {
            XCTFail("unexpected error: \(error)")
        }
    }
}
