# Log

Older status log lines and evidence, moved from `STATUS.md` to keep it short.
Newest first.

## M6 evidence (moved from STATUS.md)

`scripts/check.sh` passes locally (build + 78 tests, was 76). The benchmark is
`Sources/CronBench` (an executable target, run in release mode); it parses
100,000 expressions and computes 1,000,000 next times from a fixed,
deterministic corpus and prints the timings. `docs/PERF.md` records the
numbers (2026-12-05, macOS Apple Silicon, release): parse 100,000 in 0.248 s
(2.5 µs each); next 1,000,000 in 76.594 s (76.6 µs each). The per-call next
cost is dominated by the sparse schedules in the corpus (year-2027,
February-28), which scan far ahead — inherent to a forward search, documented
in `docs/PERF.md`. `scripts/check.sh` runs the benchmark in full mode and
skips it in `--quick` mode.

The fuzz test is `Tests/CronTests/FuzzTests.swift`: a seeded (SplitMix64,
seed 0xC0FFEE) generator produces 20,000 random strings (plus hand-picked
pathological ones) and asserts every input, in every dialect, either parses or
throws a `CronError` — never a crash or a hang. "Never hangs" is guaranteed
structurally (the parser's loops are bounded by field ranges and input length)
and proven empirically by the test completing in bounded time. 2 new tests.

- 2026-12-05: M6 done — benchmark (`Sources/CronBench`, release mode) parses
  100,000 expressions and computes 1,000,000 next times from a fixed corpus;
  numbers recorded in `docs/PERF.md`. Seeded fuzz test (20,000 random +
  pathological strings, all dialects) asserts every input parses or errors,
  never crashes or hangs. `check.sh` runs the benchmark in full mode, skips it
  in `--quick`. Decision 0007. `check.sh` passes locally (78 tests).

## M5 evidence (moved from STATUS.md)

`scripts/check.sh` passes locally (build + 76 tests, was 65). The describer is
`Sources/Cron/Description.swift`; `CronExpression.description` exposes it. It
builds the English from the *resolved* value sets the parser produces (decision
0006), so `1-5` and `1,2,3,4,5` describe the same schedule and `*/15` reads
"every 15 minutes". A set is phrased as a range when contiguous, a step when a
clean progression of 3+ values, a list otherwise. Macros, Vixie/POSIX time and
day forms, Quartz seconds/year, and the Vixie OR rule are all covered.
`Tests/CronTests/DescriptionTests.swift` pins the wording for each field form
and combination, and the README lists six sample outputs that
`DescriptionTests.testReadmeSamples` also pins, so the two can't drift.

One describer bug found by the tests: a bare-star hour (all 24 values are
contiguous) wrongly took the "between 00:00 and 23:59" branch for a stepped
minute; fixed by excluding `hour.isBareStar` from that branch.

- 2026-12-05: M5 done — plain-English descriptions for every expression the
  parser accepts. Describer built from resolved value sets (decision 0006);
  `CronExpression.description` added. 11 new tests pin wording for macros,
  Vixie/POSIX and Quartz time/day/month/day-form/year forms and the OR rule;
  README lists six samples that are also tests. Fixed a bare-star-hour bug in
  the stepped-minute branch. `check.sh` passes locally (76 tests).

## M4 evidence (moved from STATUS.md)

`scripts/check.sh` passes locally (build + 65 tests). Quartz extras are in
`Sources/Cron/Parser.swift` (parsing) and `Sources/Cron/NextPrevious.swift`
(scheduling). Day forms: `L` (last day), `L-n`, `W` (nearest weekday), `LW`
(last weekday of the month), `#` (nth weekday), `xL` (last weekday). A seconds
field and an optional year field are parsed; the Quartz rule that exactly one
of day-of-month and day-of-week is `?` is enforced. Seconds are threaded through
`next`/`previous`/`firstTime`/`lastTime`/`make`, so Quartz matches at second
granularity while Vixie/POSIX stay at the top of the minute. Unsatisfiable
forms (e.g. a 5th Saturday in a 4-Saturday month) resolve to no day and the
searcher skips the month rather than looping. `Tests/CronTests/ParserTests.swift`
gains day-form parse and error tests; `NextPreviousTests.swift` gains
seconds/year/day-form next/previous tests. Decision 0005 records the rules.

Conformance: the 31 remaining `expected-failures.txt` entries all use
croniter's own extended format (6-field seconds with both dom/dow non-`?`,
`L` mixed into lists, `L5` last-weekday, 7-field year with dow) and do not
conform to the Quartz documentation oracle, so they stay non-applicable. The
Quartz documentation examples are covered by the unit tests instead.

- 2026-12-04: M4 done — Quartz extras: day forms `L`/`L-n`/`W`/`LW`/`#`/`xL`, a
  seconds field, an optional year field, and the `?` rule. Seconds threaded through
  next/previous so Quartz matches at second granularity. Parser + next/previous tests
  for every form; decision 0005. `check.sh` passes locally (65 tests).

## M3 evidence (moved from STATUS.md)

`scripts/check.sh` passes locally (build + 53 tests). `DSTPolicy` (`.cronie`
default, `.shiftByTransition`) is a parameter on `next`/`previous`/`upcoming`
(`Sources/Cron/DSTPolicy.swift`). `Searcher.make` resolves each candidate wall
time by building it at each distinct UTC offset in effect around that local
date: one valid candidate → unambiguous; none → gap (`.cronie` snaps to the gap
end, `.shiftByTransition` keeps Foundation's forward-shift); two → overlap
(both run once, at the first occurrence). This is needed because Foundation
resolves overlaps inconsistently across zones (New York → first, Lord Howe →
second). `Tests/CronTests/DSTTests.swift` (9 tests) covers spring gaps
(America/New_York, Europe/London, Australia/Lord_Howe 30-min), fall overlaps
(New York, Lord Howe), a no-DST zone (UTC), a job outside the gap, and
`previous`/`upcoming` across a transition. `docs/DST.md` documents both policies
with worked examples that are the same as the tests; decision 0004 records the
policy.

## M2 evidence (moved from STATUS.md)

`scripts/check.sh` passes locally (build + 44 tests). `next(after:in:)`,
`previous(before:in:)`, and the lazy `upcoming(after:in:count:)` sequence are in
`Sources/Cron/NextPrevious.swift`. Matching is wall-clock in the caller's time
zone; day matching follows the dialect's dom/dow rule (Vixie OR rule, decision
0002). Matching hours/minutes are precomputed and sorted, so long gaps are jumped
over; an impossible date (e.g. Feb 30) throws `CronError.noMatchingTime` instead
of looping. `next` is strictly after, `previous` strictly before.
`Tests/CronTests/NextPreviousTests.swift` (13 tests) covers basic next/previous,
strictness, the dom/dow OR rule, fail-fast on impossible dates, the upcoming
sequence, and a non-UTC time zone.

Conformance: all 41 Vixie-applicable croniter cases pass and were removed from
`expected-failures.txt` (73 → 31). The 31 remaining are non-applicable: 8 are
croniter's own 6/7-field seconds/year format and 23 use Quartz-only syntax (`L`,
`W`, `#`, or `?`) the Vixie dialect does not parse. The harness enforces the list.

## Log

- 2026-12-04: M3 done — `DSTPolicy` (`.cronie` default / `.shiftByTransition`) on
  `next`/`previous`/`upcoming`; `Searcher.make` resolves gaps (snap to gap end vs
  shift) and overlaps (first occurrence) explicitly because Foundation is
  inconsistent across zones. 9 DST tests (NY/London/Lord_Howe spring gaps, NY/Lord_Howe
  fall overlaps, no-DST, outside-gap, previous/upcoming across a transition) and
  `docs/DST.md`. `check.sh` passes locally (53 tests).
- 2026-12-04: M2 done — `next`/`previous`/`upcoming` (wall-clock, dom/dow OR rule,
  fail-fast on impossible dates), 13 unit tests, and `expected-failures.txt` shrunk
  73 → 31 (all 41 Vixie-applicable croniter cases pass). `check.sh` passes locally
  (44 tests).
- 2026-12-04: M1 done — parser for POSIX/Vixie/Quartz (dialects explicit, never
  guessed), 30 unit tests, and the conformance harness fixed to use the throwing
  initializer. `check.sh` passes locally (31 tests).
- 2026-12-04: M0 done — Package, `scripts/check.sh`, CI workflow, converted 73 croniter
  cases with `SOURCE.md` and `scripts/convert_croniter.py`, conformance harness, and
  `expected-failures.txt` (73 entries). `check.sh` passes locally.
- 2026-12-04: repository set up with README, AGENTS, ROADMAP and STATUS.
