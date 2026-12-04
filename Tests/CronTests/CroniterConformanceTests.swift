import XCTest
import Foundation
import Cron

/// One croniter conformance case, as stored in `cases.json`.
private struct CroniterCase: Decodable {
    let id: String
    let expression: String
    let base: String
    let direction: String
    let expected: String
    let source: String
}

/// The M0 conformance harness: loads every croniter case and runs it.
///
/// Cases that are expected to fail are listed in
/// `Tests/Conformance/expected-failures.txt`, one case and reason per line.
/// The harness fails if a listed case starts passing, so the list only ever
/// shrinks. It also fails on stale entries (a listed id that is no longer in
/// `cases.json`).
final class CroniterConformanceTests: XCTestCase {
    /// The cases are naive (timezone-less) wall-clock times, so they are
    /// parsed and computed in a fixed time zone: UTC.
    private static let timeZone = TimeZone(identifier: "UTC")!

    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        f.timeZone = timeZone
        return f
    }()

    private static func parse(_ s: String) -> Date {
        guard let d = formatter.date(from: s) else {
            fatalError("unparseable date in conformance data: \(s)")
        }
        return d
    }

    private func loadCases() throws -> [CroniterCase] {
        guard let url = Bundle.module.url(forResource: "cases",
                                          withExtension: "json",
                                          subdirectory: "Conformance/croniter") else {
            throw HarnessError.resourceMissing("Conformance/croniter/cases.json")
        }
        let data = try Data(contentsOf: url)
        let cases = try JSONDecoder().decode([CroniterCase].self, from: data)
        guard !cases.isEmpty else {
            throw HarnessError.emptyCases
        }
        return cases
    }

    /// Returns the expected-failure ids with their reasons.
    private func loadExpectedFailures() throws -> [String: String] {
        guard let url = Bundle.module.url(forResource: "expected-failures",
                                          withExtension: "txt",
                                          subdirectory: "Conformance") else {
            throw HarnessError.resourceMissing("Conformance/expected-failures.txt")
        }
        let text = try String(contentsOf: url, encoding: .utf8)
        var result: [String: String] = [:]
        for rawLine in text.split(separator: "\n") {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") { continue }
            let parts = line.split(separator: " ", maxSplits: 1)
            let id = String(parts[0])
            let reason = parts.count > 1 ? String(parts[1]) : ""
            if result[id] != nil {
                throw HarnessError.duplicateExpectedFailure(id)
            }
            result[id] = reason
        }
        return result
    }

    private func run(_ c: CroniterCase) -> (passed: Bool, detail: String) {
        let base = Self.parse(c.base)
        let expected = Self.parse(c.expected)
        do {
            let expr = try CronExpression(raw: c.expression, dialect: .vixie)
            let got: Date
            switch c.direction {
            case "next":
                got = try expr.next(after: base, in: Self.timeZone)
            case "prev":
                got = try expr.previous(before: base, in: Self.timeZone)
            default:
                return (false, "unknown direction \(c.direction)")
            }
            return got == expected ? (true, "") : (false, "got \(got), want \(expected)")
        } catch {
            return (false, "threw \(error)")
        }
    }

    func testCroniterConformance() throws {
        let cases = try loadCases()
        let expectedFailures = try loadExpectedFailures()

        // Stale entries: listed ids that are no longer in cases.json.
        let ids = Set(cases.map(\.id))
        for id in expectedFailures.keys where !ids.contains(id) {
            XCTFail("expected-failures.txt lists unknown case \(id)")
        }

        for c in cases {
            let reason = expectedFailures[c.id]
            let result = run(c)
            if reason != nil {
                if result.passed {
                    XCTFail("\(c.id) is listed in expected-failures.txt but now passes — remove it (reason: \(reason!))")
                }
            } else if !result.passed {
                XCTFail("\(c.id) failed: \(result.detail)")
            }
        }
    }
}

private enum HarnessError: Error, CustomStringConvertible {
    case resourceMissing(String)
    case emptyCases
    case duplicateExpectedFailure(String)

    var description: String {
        switch self {
        case .resourceMissing(let p): return "missing conformance resource \(p)"
        case .emptyCases: return "cases.json decoded to zero cases"
        case .duplicateExpectedFailure(let id): return "duplicate expected-failure entry \(id)"
        }
    }
}
