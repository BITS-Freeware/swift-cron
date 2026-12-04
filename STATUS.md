# Status

- **Current milestone:** M2 (next and previous)
- **Last done:** M1 — parsing for POSIX, Vixie, and Quartz (2026-12-04).
- **Next step:** M2 — `next(after:in:)` and `previous(before:in:)` + lazy upcoming sequence.
- **Blocked on:** nothing.

## M1 evidence

`scripts/check.sh` passes locally (build + 31 tests). `Tests/CronTests/ParserTests.swift`
(30 tests) covers every M1 rule, valid and invalid: the three dialects, month/weekday
names, ranges, lists, steps, `*` and `?`, Sunday as 0 or 7 (normalized), the Vixie
dom/dow OR rule (a field is restricted iff not a bare `*`), Quartz's one-must-be-`?`
rule, and errors that name the field index and character position. The conformance
harness now uses the throwing initializer, so the 8 croniter cases in croniter's own
6/7-field seconds/year format are recorded as expected failures (parse-level) instead
of crashing the test process.

## Needs the Maintainer

- Nothing yet.

## Log

- 2026-12-04: repository set up with README, AGENTS, ROADMAP and STATUS.
- 2026-12-04: M0 done — Package, `scripts/check.sh`, CI workflow, converted 73 croniter
  cases with `SOURCE.md` and `scripts/convert_croniter.py`, conformance harness, and
  `expected-failures.txt` (73 entries). `check.sh` passes locally.
- 2026-12-04: M1 done — parser for POSIX/Vixie/Quartz (dialects explicit, never
  guessed), 30 unit tests, and the conformance harness fixed to use the throwing
  initializer. `check.sh` passes locally (31 tests).
