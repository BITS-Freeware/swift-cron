# Performance

M6 benchmark numbers. Recorded by `Sources/CronBench` (run via
`scripts/check.sh` in full mode, or `swift run -c release CronBench`).

## What is measured

- **parse** — 100,000 expressions parsed from a fixed 20-entry corpus (macros,
  Vixie/POSIX, ranges, steps, lists, Quartz seconds/day-forms/year), cycling
  through the corpus.
- **next** — 1,000,000 `next(after:in:)` calls from a fixed 2026-01-01 UTC
  reference date, cycling through a 10-entry corpus of dense and sparse
  schedules. The corpus is parsed once, outside the timed loop.

The corpus is fixed and deterministic, so the numbers are comparable across
runs. Times are wall-clock on the machine that ran the benchmark.

## Numbers

Recorded 2026-12-05 on macOS (Apple Silicon), Swift release build:

| Operation | Count | Total | Per call |
|-----------|-------|-------|----------|
| parse     | 100,000 | 0.248 s | 2.5 µs |
| next      | 1,000,000 | 76.594 s | 76.6 µs |

The per-call `next` cost is dominated by the sparse schedules in the corpus
(the year-2027 and February-28 expressions scan far ahead from the reference
date). Dense schedules (`* * * * *`, `*/15 * * * *`) are much faster; the
average is pulled up by the sparse ones. This is inherent to a forward
search: the cost grows with the distance to the next match.

## Reproducing

```sh
swift run -c release CronBench
```

Or run the full check, which includes the benchmark:

```sh
scripts/check.sh
```

Quick mode (`scripts/check.sh --quick`) skips the benchmark.
