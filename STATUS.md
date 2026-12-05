# Status

- **Current milestone:** M7 (Documentation and 0.1.0) — done, tagged `v0.1.0`.
- **Last done:** M7 — README API guide with examples verified by tests,
  `CHANGELOG.md`, and tag `v0.1.0` (2026-12-05).
- **Next step:** swift-cron is done. All milestones M1–M7 complete.
- **Blocked on:** nothing.

## M7 evidence

`scripts/check.sh` passes locally (build + 81 tests, was 78). The README now
has an API guide (parsing, next/previous, upcoming, descriptions) with examples
computed from a fixed reference date (2026-01-06T00:00:00Z, a Tuesday) in UTC.
`Tests/CronTests/ApiGuideTests.swift` pins the next/previous values, the
upcoming sequence, and the error example, so the README and the library can't
drift. `CHANGELOG.md` records the 0.1.0 release. Tag `v0.1.0` is on the commit
whose CI is green on both platforms.

## Needs the Maintainer

- **Move to BITS-Freeware.** The project is done and ready to move to the
  BITS-Freeware organization. This needs a person to transfer the repository
  (or add it to the org) — the agent's token only reaches this one repository
  and cannot change its settings.

## Log

Older lines are in `docs/LOG.md`.

- 2026-12-05: M7 done — README API guide (parsing, next/previous, upcoming,
  descriptions) with examples verified by `ApiGuideTests`; `CHANGELOG.md`
  added; tag `v0.1.0` pushed on a green commit. "Move to BITS-Freeware" listed
  under Needs the Maintainer. `check.sh` passes locally (81 tests).
