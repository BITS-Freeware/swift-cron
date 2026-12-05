# Status

- **Current milestone:** M6 (Performance and safety)
- **Last done:** M5 — Descriptions (2026-12-05).
- **Next step:** M6 — benchmark (parse 100,000 expressions, compute 1,000,000
  next times; record in `docs/PERF.md`) with a quick mode in `scripts/check.sh`,
  and a seeded fuzz test that every input parses or errors, never crashes or
  hangs.
- **Blocked on:** nothing.

## M5 evidence

`scripts/check.sh` passes locally (build + 76 tests, was 65). The describer is
`Sources/Cron/Description.swift`; `CronExpression.description` exposes it. It
builds the English from the *resolved* value sets the parser produces (decision
0006), so `1-5` and `1,2,3,4,5` describe the same schedule and `*/15` reads
"every 15 minutes". A set is phrased as a range when contiguous, a step when a
clean progression of 3+ values, a list otherwise. Macros, Vixie/POSIX time and
day forms, Quartz seconds/year, and the Vixie OR rule are all covered.
`Tests/CronTests/DescriptionTests.swift` pins the wording for each field form
and combination, and the README now lists six sample outputs that
`DescriptionTests.testReadmeSamples` also pins, so the two can't drift.

One describer bug found by the tests: a bare-star hour (all 24 values are
contiguous) wrongly took the "between 00:00 and 23:59" branch for a stepped
minute; fixed by excluding `hour.isBareStar` from that branch.

## Needs the Maintainer

- Nothing yet.

## Log

Older lines are in `docs/LOG.md`.

- 2026-12-05: M5 done — plain-English descriptions for every expression the
  parser accepts. Describer built from resolved value sets (decision 0006);
  `CronExpression.description` added. 11 new tests pin wording for macros,
  Vixie/POSIX and Quartz time/day/month/day-form/year forms and the OR rule;
  README lists six samples that are also tests. Fixed a bare-star-hour bug in
  the stepped-minute branch. `check.sh` passes locally (76 tests).
