# Conformance source: croniter

The cases in `cases.json` are derived from the test suite of
[croniter](https://github.com/kiorky/croniter), a Python cron-expression
library. They are the oracle for swift-cron's next/previous run-time
computation.

- Upstream repository: https://github.com/kiorky/croniter.git
- Commit: `d409aa546f8305740c7f107fe1d28fa785c12fc7`
- License: MIT (Copyright (C) 2010-2012 Matsumoto Taichi). The MIT license
  permits this use and redistribution; the full text is at
  https://github.com/kiorky/croniter/blob/master/LICENSE.
- Source file: `src/croniter/tests/test_croniter.py`

## How the cases were produced

`scripts/convert_croniter.py` parses croniter's hand-written unittest
methods, extracts each `(expression, base, direction)` triple, and uses
croniter itself (v7.0.0) as the oracle to compute the expected next or
previous time. The result is a list of naive (timezone-less) cases.

## What is covered and what is not

- **Covered here:** naive next/previous run-time cases (73), including
  ranges, steps, lists, leap-day and end-of-month edge cases.
- **Not covered here:** timezone-aware and daylight-saving-time cases.
  croniter's tz tests use pytz/zoneinfo localisation and croniter-specific
  options (`expand_from_start_time`) that do not map to swift-cron's API.
  swift-cron's DST and timezone behaviour is covered by its own dedicated
  tests (see `Tests/SwiftCronTests/DSTTests.swift`), which are the
  authoritative source for that behaviour.

## Re-running the conversion

To regenerate `cases.json` from a fresh croniter checkout:

```sh
python3 -m venv .venv && .venv/bin/pip install croniter
.venv/bin/python scripts/convert_croniter.py <path-to-croniter-checkout> Tests/Conformance/croniter
```
