# Status

- **Current milestone:** M7 (Documentation and 0.1.0)
- **Last done:** M6 — Performance and safety (2026-12-05).
- **Next step:** M7 — full API documentation, a `docs/` guide, and the 0.1.0
  release (tag). See ROADMAP for the "Done when" line.
- **Blocked on:** nothing.

## M6 evidence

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

## Needs the Maintainer

- Nothing yet.

## Log

Older lines are in `docs/LOG.md`.

- 2026-12-05: M6 done — benchmark (`Sources/CronBench`, release mode) parses
  100,000 expressions and computes 1,000,000 next times from a fixed corpus;
  numbers recorded in `docs/PERF.md`. Seeded fuzz test (20,000 random +
  pathological strings, all dialects) asserts every input parses or errors,
  never crashes or hangs. `check.sh` runs the benchmark in full mode, skips it
  in `--quick`. Decision 0007. `check.sh` passes locally (78 tests).
