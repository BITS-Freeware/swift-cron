# Roadmap

Goal: `swift-cron` 0.1.0, a dependency-free Swift library (5.10+, macOS 13+, iOS 16+, Linux) that parses cron expressions, validates them with precise errors, describes them in English, and computes the next and previous matching times in any IANA time zone, with the same results as the established cron implementations.

Fixed choices: Swift Package Manager only; one library product, `Cron`; no dependencies outside the Swift standard library and Foundation; MIT license; `scripts/check.sh` runs exactly what CI runs (`ubuntu-latest` and `macos-latest`, free on public repositories). Dialects are explicit options, never guessed: POSIX (five fields), Vixie/cronie (names, steps, ranges, `@hourly` and friends, `@reboot` parsed but never scheduled), and Quartz (seconds and optional year fields, `?`, `L`, `W`, `#`). Time zone arithmetic uses Foundation's `Calendar` and `TimeZone`, which exist on Linux. Daylight saving time follows cronie's rules by default (a time skipped by a spring-forward runs once at the first valid minute after it for fixed-time jobs; a repeated hour runs once), with the other common behavior as an option; both are documented in `docs/DST.md`.

Oracles:
- The POSIX `crontab` specification and the cronie `crontab(5)` manual: every rule written into tests, with the rule quoted in a comment.
- The Quartz `CronExpression` documentation: every field rule and special character.
- croniter's test suite (github.com/kiorky/croniter, MIT): its next and previous time cases, converted once by a script in `scripts/` into JSON under `Tests/Conformance/croniter/` with a `SOURCE.md` naming the upstream commit and license, and the script kept so the conversion can be redone.
- Properties: for seeded random expressions and start times, `previous(next(t)) <= t`, every result matches the expression, and no matching minute is skipped between `t` and `next(t)` (checked by brute force over short ranges).

## M0: Skeleton and CI
Package `Cron`, `scripts/check.sh` (swift build, swift test), `.github/workflows/ci.yml` on `ubuntu-latest` and `macos-latest`, and the converted croniter cases with their `SOURCE.md`. A test harness that loads every case and runs it. Cases expected to fail for now are listed in `Tests/Conformance/expected-failures.txt`, one case and reason per line, never skipped silently; the harness fails if a listed case starts passing, so the list only ever shrinks.
Done when: `scripts/check.sh` passes locally and on CI.

## M1: Parsing
The three dialects, month and weekday names, ranges, lists, steps, `*` and `?`, Sunday as 0 or 7, the day-of-month and day-of-week OR rule of Vixie cron (and Quartz's rule that one must be `?`), and errors that name the field and character position.
Done when: unit tests cover every rule in the oracles above, valid and invalid.

## M2: Next and previous
`next(after:in:)` and `previous(before:in:)`, and a lazy sequence of upcoming times, fast enough to jump over long gaps (for example February 30 never matches and must fail fast, not loop).
Done when: every croniter case that applies passes, and `expected-failures.txt` is empty for them.

## M3: Daylight saving time
The DST rules from Fixed choices, tested in time zones with spring-forward and fall-back transitions at different hours (America/New_York, Europe/London, Australia/Lord_Howe with its 30-minute shift, and one zone with no DST).
Done when: tests cover jobs inside, before and after each transition in each zone, and `docs/DST.md` describes the behavior with examples that are also tests.

## M4: Quartz extras
`L` (last day, last weekday of the month), `W` (nearest weekday), `#` (nth weekday), seconds and years.
Done when: every Quartz documentation example is a passing test.

## M5: Descriptions
Plain-English descriptions ("At 09:30 on Monday through Friday", "Every 15 minutes, between 08:00 and 17:59") for every expression the parser accepts.
Done when: tests cover each field form and combination in the oracles, and the README lists sample outputs that are also tests.

## M6: Performance and safety
A benchmark (parse 100,000 expressions and compute 1,000,000 next times; record the times in `docs/PERF.md`) with a quick mode in `scripts/check.sh`, and a seeded fuzz test that every input string either parses or fails with an error, never a crash or a hang.
Done when: the benchmark and fuzz test run in `scripts/check.sh` and `docs/PERF.md` records the numbers.

## M7: Documentation and 0.1.0
README API guide with examples verified against the real API by a test, `CHANGELOG.md`, and tag `v0.1.0`.
Done when: the tag is pushed on a commit whose CI is green on both platforms. Then list "Move to BITS-Freeware" under Needs the Maintainer.
