# Daylight saving time

A cron schedule is wall-clock time in a time zone. When that zone observes
daylight saving time (DST), two transitions make a naive "build the wall-clock
date" approach ambiguous. This document describes how `Cron` resolves them.
Every example below is also a test in `Tests/CronTests/DSTTests.swift`.

## The two transitions

- **Spring-forward (a gap):** the clock jumps forward, so a range of wall times
  does not exist. A job scheduled inside the gap has no valid instant.
- **Fall-back (an overlap):** the clock jumps back, so a range of wall times
  occurs twice. A job scheduled inside the overlap has two valid instants.

## Policies

`next`, `previous` and `upcoming` take a `dstPolicy` (default `.cronie`):

- **`.cronie`** — the default, following cronie's rules:
  - A time skipped by a spring-forward **runs once at the first valid minute
    after the gap** (the gap end).
  - A repeated (fall-back) hour **runs once**, in its first occurrence.
- **`.shiftByTransition`** — the other common behavior:
  - A skipped time runs at the wall time **shifted by the transition amount**.
  - A repeated hour still runs once, in its first occurrence.

Both policies run a fall-back overlap **once, at the first occurrence**. They
differ only in how a spring-forward gap is handled.

## 2026 transition instants used by the tests

| Zone | Spring-forward | Fall-back |
|---|---|---|
| `America/New_York` | 2026-03-08 02:00 EST → 03:00 EDT (gap 02:00–02:59) | 2026-11-01 02:00 EDT → 01:00 EST (overlap 01:00–01:59) |
| `Europe/London` | 2026-03-29 01:00 GMT → 02:00 BST (gap 01:00–01:59) | 2026-10-25 02:00 BST → 01:00 GMT (overlap 01:00–01:59) |
| `Australia/Lord_Howe` | 2026-10-04 02:00 LHST → 02:30 LHDT (gap 02:00–02:29) | 2026-04-05 02:00 LHDT → 01:30 LHST (overlap 01:30–01:59) |

## Examples

### Spring-forward gap — New York

A `30 2 * * *` job (02:30) on the spring-forward day. The wall time 02:30 does
not exist (the gap is 02:00–02:59).

| Policy | Result | UTC |
|---|---|---|
| `.cronie` | gap end 03:00 EDT | 2026-03-08 07:00 |
| `.shiftByTransition` | 02:30 → 03:30 EDT | 2026-03-08 07:30 |

### Spring-forward gap — London

A `30 1 * * *` job (01:30) on the spring-forward day. The wall time 01:30 does
not exist (the gap is 01:00–01:59 GMT).

| Policy | Result | UTC |
|---|---|---|
| `.cronie` | gap end 02:00 BST | 2026-03-29 01:00 |
| `.shiftByTransition` | 01:30 → 02:30 BST | 2026-03-29 01:30 |

### Spring-forward gap — Lord Howe (30-minute shift)

A `15 2 * * *` job (02:15) on the spring-forward day. The wall time 02:15 does
not exist (the gap is 02:00–02:29, a 30-minute gap).

| Policy | Result | UTC |
|---|---|---|
| `.cronie` | gap end 02:30 LHDT | 2026-10-03 15:30 |
| `.shiftByTransition` | 02:15 → 02:45 LHDT | 2026-10-03 15:45 |

### Fall-back overlap — New York

A `30 1 * * *` job (01:30) on the fall-back day. The wall time 01:30 occurs
twice (the overlap is 01:00–01:59). Both policies run it once, at the first
occurrence.

| Policy | Result | UTC |
|---|---|---|
| `.cronie` | first 01:30 EDT | 2026-11-01 05:30 |
| `.shiftByTransition` | first 01:30 EDT | 2026-11-01 05:30 |

### Fall-back overlap — Lord Howe (30-minute shift)

A `45 1 * * *` job (01:45) on the fall-back day. The wall time 01:45 occurs
twice (the overlap is 01:30–01:59). Both policies run it once, at the first
occurrence.

| Policy | Result | UTC |
|---|---|---|
| `.cronie` | first 01:45 LHDT | 2026-04-04 14:45 |
| `.shiftByTransition` | first 01:45 LHDT | 2026-04-04 14:45 |

### No-DST zone

A `30 2 * * *` job (02:30) in `UTC` (no DST). The wall time round-trips and
runs at 02:30 UTC under both policies.

| Policy | Result | UTC |
|---|---|---|
| `.cronie` | 02:30 UTC | 2026-01-01 02:30 |
| `.shiftByTransition` | 02:30 UTC | 2026-01-01 02:30 |

### A job not in the gap is unaffected

A `0 4 * * *` job (04:00) in New York on the spring-forward day. 04:00 EDT
exists, so the job runs at 04:00 EDT under both policies.

| Policy | Result | UTC |
|---|---|---|
| `.cronie` | 04:00 EDT | 2026-03-08 08:00 |
| `.shiftByTransition` | 04:00 EDT | 2026-03-08 08:00 |

### `previous()` across a transition

`previous(before:)` for a `30 2 * * *` New York job, before 04:00 EDT on the
spring-forward day. The matching wall time 02:30 is in the gap; cronie resolves
it to the gap end (03:00 EDT), which is before 04:00 EDT.

| Policy | Result | UTC |
|---|---|---|
| `.cronie` | gap end 03:00 EDT | 2026-03-08 07:00 |

### `upcoming()` across a transition

`upcoming(after:count:)` for a `30 2 * * *` New York job, starting after
2026-03-07 12:00 EST. The gap day yields the gap end (03:00 EDT) once, then the
following days' 02:30.

| # | Result | UTC |
|---|---|---|
| 1 | 2026-03-08 gap end 03:00 EDT | 2026-03-08 07:00 |
| 2 | 2026-03-09 02:30 EDT | 2026-03-09 06:30 |
| 3 | 2026-03-10 02:30 EDT | 2026-03-10 06:30 |

## How detection works

For each candidate wall time, the library builds the instant at each distinct
UTC offset in effect around that local date (a transition happens at most once
per day, so sampling across a day brackets both the pre- and post-transition
offsets). A candidate instant is valid if the zone's offset there equals the
offset that produced it.

- **Exactly one valid candidate** → the time is unambiguous; use it.
- **None** → the time is in a gap. `.cronie` snaps to the gap end (the first
  valid minute after it); `.shiftByTransition` keeps Foundation's
  forward-shift.
- **Two** → the time is in an overlap. Both policies run it once, at the first
  (earlier) occurrence.

Foundation's `Calendar.date(from:)` resolves these on its own, but
inconsistently across zones (it maps a New York overlap to the first occurrence
and a Lord Howe overlap to the second), so the library does not rely on it.
