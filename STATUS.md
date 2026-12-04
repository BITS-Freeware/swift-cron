# Status

- **Current milestone:** M3 (daylight saving time)
- **Last done:** M2 — next/previous and upcoming sequence (2026-12-04).
- **Next step:** M3 — DST rules, tested in zones with spring-forward/fall-back at
  different hours (America/New_York, Europe/London, Australia/Lord_Howe 30-min shift,
  and one no-DST zone). Write `docs/DST.md`.
- **Blocked on:** nothing.

## M2 evidence

`scripts/check.sh` passes locally (build + 44 tests). `next(after:in:)`,
`previous(before:in:)`, and the lazy `upcoming(after:in:count:)` sequence are
implemented in `Sources/Cron/NextPrevious.swift`. Matching is wall-clock in the
caller's time zone; day matching follows the dialect's dom/dow rule (Vixie OR rule,
decision 0002). Within a day, matching hours/minutes are precomputed and sorted, so
long gaps are jumped over; an impossible date (e.g. Feb 30) throws
`CronError.noMatchingTime` instead of looping. `next` is strictly after, `previous`
strictly before (a candidate minute M qualifies for `previous` iff `M:00 < before`,
so the base's own minute counts when it has nonzero seconds). `Tests/CronTests/
NextPreviousTests.swift` (13 tests) covers basic next/previous, strictness, the
dom/dow OR rule, fail-fast on impossible dates, the upcoming sequence, and a
non-UTC time zone.

Conformance: all 41 Vixie-applicable croniter cases now pass and were removed from
`expected-failures.txt` (it shrank 73 → 31). The 31 remaining are non-applicable:
8 are croniter's own 6/7-field seconds/year format (not 5-field Vixie) and 23 use
Quartz-only syntax (`L`, `W`, `#`, or `?` in a 5-field context) the Vixie dialect
does not parse. The harness enforces the list: it fails if a listed case starts
passing or an unlisted case fails.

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
- 2026-12-04: M2 done — `next`/`previous`/`upcoming` (wall-clock, dom/dow OR rule,
  fail-fast on impossible dates), 13 unit tests, and `expected-failures.txt` shrunk
  73 → 31 (all 41 Vixie-applicable croniter cases pass). `check.sh` passes locally
  (44 tests).
