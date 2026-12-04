# Status

- **Current milestone:** M1 (parsing)
- **Last done:** M0 — skeleton, CI, and the croniter conformance harness (2026-12-04).
- **Next step:** M1 — parse the three dialects (POSIX, Vixie, Quartz) with precise errors.
- **Blocked on:** nothing.

## M0 evidence

`scripts/check.sh` passes locally (build + test). The conformance harness loads all
73 croniter cases from `Tests/Conformance/croniter/cases.json` and runs them; all 73
are listed in `Tests/Conformance/expected-failures.txt` (next/previous not implemented
yet). The harness is verified to fail when a listed case starts passing and when a
listed id is stale. CI runs the same `check.sh` on `ubuntu-latest` and `macos-latest`.

## Needs the Maintainer

- Nothing yet.

## Log

- 2026-12-04: repository set up with README, AGENTS, ROADMAP and STATUS.
- 2026-12-04: M0 done — Package, `scripts/check.sh`, CI workflow, converted 73 croniter
  cases with `SOURCE.md` and `scripts/convert_croniter.py`, conformance harness, and
  `expected-failures.txt` (73 entries). `check.sh` passes locally.
