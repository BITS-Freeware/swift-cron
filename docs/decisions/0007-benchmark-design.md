# 0007 — Benchmark design

## Context

M6 asks for a benchmark that parses 100,000 expressions and computes
1,000,000 next times, with the numbers recorded in `docs/PERF.md`. A
benchmark is only meaningful if it is deterministic (comparable across runs
and machines) and measures the right thing.

## Decision

The benchmark lives in a small executable target, `Sources/CronBench`, and is
run in **release** mode (`swift run -c release CronBench`). It uses a **fixed,
deterministic corpus** — a small set of representative expressions cycled to
reach the required counts — so the numbers are comparable across runs. The
next-time loop **parses the corpus once, outside the timed loop**, so it
measures the cost of scheduling, not re-parsing. A fixed reference date
(2026-01-01 UTC) keeps the run deterministic and avoids `noMatchingTime` for
the year-restricted expression once 2027 passes.

`scripts/check.sh` runs the benchmark in full mode and skips it in `--quick`
mode, so the fast loop stays fast. The fuzz test is part of `swift test` and
runs in both modes.

Consequences:

- Numbers in `docs/PERF.md` are wall-clock on the recording machine and are
  labelled as such; they are comparable across runs on the same machine, not
  absolute.
- The per-call `next` cost is dominated by the sparse schedules in the corpus
  (year-2027, February-28), which scan far ahead from the reference date. This
  is inherent to a forward search and is documented in `docs/PERF.md` rather
  than hidden.
- Adding an executable target is the cleanest way to keep the benchmark out of
  the library and out of the test target, without a dependency.
