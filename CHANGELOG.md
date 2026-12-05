# Changelog

All notable changes to swift-cron are listed here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the project
adheres to [Semantic Versioning](https://semver.org/).

## [0.1.0] - 2026-12-05

First tagged release.

### Added

- Parsing of cron expressions in three explicit dialects: POSIX, Vixie/cronie
  and Quartz. Dialects are always given explicitly and never guessed.
- `CronExpression(raw:dialect:)` throwing initializer, with
  `CronError.invalidExpression(field:position:reason:)` naming the field and
  character position of the first problem.
- `next(after:in:dstPolicy:)` and `previous(before:in:dstPolicy:)` for the
  next and previous matching times in any time zone, with daylight-saving
  transitions handled by an explicit `DSTPolicy` (default `.cronie`).
- `upcoming(after:in:dstPolicy:count:)`, a lazy forward-only sequence of
  upcoming matching times.
- Plain-English `description` for every parsed expression, built from the
  parser's resolved value sets so equivalent forms describe the same schedule.
- Support for Vixie/POSIX macros (`@hourly`, `@daily`, `@reboot`, and the rest),
  ranges, steps, lists, and the Vixie day-of-month/day-of-week OR rule.
- Support for Quartz seconds, the `?` day fields, `L`/`LW`/`nW`/`n#m`/`nL` day
  forms, and an optional year field.
- A deterministic benchmark (`Sources/CronBench`) and a seeded fuzz test.
- `docs/PERF.md` with recorded benchmark numbers.

### Notes

- No dependencies. Builds on macOS, iOS and Linux using only the Swift
  standard library and the Foundation APIs available on Linux.
