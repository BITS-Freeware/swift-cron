# Status

- **Current milestone:** M5 (Descriptions)
- **Last done:** M4 — Quartz extras (2026-12-04).
- **Next step:** M5 — plain-English descriptions for every expression the
  parser accepts.
- **Blocked on:** nothing.

## M4 evidence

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

## Needs the Maintainer

- Nothing yet.

## Log

Older lines are in `docs/LOG.md`.

- 2026-12-04: M4 done — Quartz extras: day forms `L`/`L-n`/`W`/`LW`/`#`/`xL`, a
  seconds field, an optional year field, and the `?` rule. Seconds threaded through
  next/previous so Quartz matches at second granularity. Parser + next/previous tests
  for every form; decision 0005. `check.sh` passes locally (65 tests).
