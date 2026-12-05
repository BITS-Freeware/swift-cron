// CronBench — the M6 benchmark.
//
// Parses 100,000 expressions and computes 1,000,000 next times, then prints
// the timings. `scripts/check.sh` runs this in full mode and records the
// numbers in docs/PERF.md. The corpus is fixed and deterministic so the
// numbers are comparable across runs and machines.

import Cron
import Foundation

// A fixed, representative corpus: macros, plain Vixie/POSIX, ranges, steps,
// lists, and Quartz forms (seconds, day forms, year). Each entry is
// (raw, dialect).
let corpus: [(raw: String, dialect: Dialect)] = [
    ("0 9 * * 1-5", .vixie),
    ("*/15 * * * *", .vixie),
    ("0 0 1 1 *", .vixie),
    ("30 4,16 * * *", .vixie),
    ("0 0-23/2 * * *", .vixie),
    ("5 4 * * 0", .vixie),
    ("@hourly", .vixie),
    ("@daily", .vixie),
    ("0 0 12 6 *", .vixie),
    ("15,45 8-17/2 * * 1-5", .vixie),
    ("0 0 9 ? * 6#3", .quartz),
    ("0 0 0 1/15 * ?", .quartz),
    ("0 0 9 LW * ?", .quartz),
    ("0 15 10 ? * 2L", .quartz),
    ("0 0 0 1 1 ? 2027", .quartz),
    ("*/10 * * * * ?", .quartz),
    ("0 0 0 15W * ?", .quartz),
    ("30 4 1,15 ? * 1#2", .quartz),
    ("0 0 9 ? * MON-FRI", .quartz),
    ("0 0 0 28 2 ?", .quartz),
]

let parseCount = 100_000
let nextCount = 1_000_000

// Expressions used for the next-time loop. A mix of dense (many matches) and
// sparse (few matches) schedules so the search cost is exercised both ways.
let nextCorpus: [(raw: String, dialect: Dialect)] = [
    ("* * * * *", .vixie),
    ("0 9 * * 1-5", .vixie),
    ("*/15 * * * *", .vixie),
    ("0 0 1 1 *", .vixie),
    ("0 0 9 ? * 6#3", .quartz),
    ("0 0 0 1/15 * ?", .quartz),
    ("0 0 9 LW * ?", .quartz),
    ("0 15 10 ? * 2L", .quartz),
    ("0 0 0 1 1 ? 2027", .quartz),
    ("0 0 0 28 2 ?", .quartz),
]

func timeParse() -> TimeInterval {
    let start = Date()
    var i = 0
    while i < parseCount {
        let e = corpus[i % corpus.count]
        _ = try! CronExpression(raw: e.raw, dialect: e.dialect)
        i += 1
    }
    return Date().timeIntervalSince(start)
}

func timeNext() -> TimeInterval {
    let tz = TimeZone(identifier: "UTC")!
    // A fixed reference date keeps the benchmark deterministic and avoids
    // noMatchingTime for the year-restricted expression once 2027 passes.
    let ref = Date(timeIntervalSince1970: 1_767_225_600) // 2026-01-01T00:00:00Z
    // Parse the corpus once, outside the timed loop: the benchmark measures
    // the cost of computing next times, not re-parsing.
    let exprs: [CronExpression] = nextCorpus.map {
        try! CronExpression(raw: $0.raw, dialect: $0.dialect)
    }
    let start = Date()
    var i = 0
    while i < nextCount {
        _ = try! exprs[i % exprs.count].next(after: ref, in: tz)
        i += 1
    }
    return Date().timeIntervalSince(start)
}

let parseSeconds = timeParse()
let nextSeconds = timeNext()

let parsePer = parseSeconds / Double(parseCount)
let nextPer = nextSeconds / Double(nextCount)

print("swift-cron benchmark")
print("parse: \(parseCount) expressions in \(String(format: "%.3f", parseSeconds)) s (\(String(format: "%.1f", parsePer * 1_000_000)) us each)")
print("next:  \(nextCount) next times in \(String(format: "%.3f", nextSeconds)) s (\(String(format: "%.1f", nextPer * 1_000_000)) us each)")
