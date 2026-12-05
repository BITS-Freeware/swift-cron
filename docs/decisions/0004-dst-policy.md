# 0004 — Daylight saving time policy

## Context

A cron schedule is wall-clock time in a time zone. When that zone observes DST,
two transitions make a naive "build the wall-clock date" approach ambiguous:

- **Spring-forward (a gap):** the clock jumps forward, so a range of wall times
  does not exist (e.g. America/New_York 2026-03-08: 02:00–02:59 is skipped, the
  clock goes 01:59 → 03:00). A job scheduled inside the gap (e.g. 02:30) has no
  valid instant.
- **Fall-back (an overlap):** the clock jumps back, so a range of wall times
  occurs twice (e.g. 2026-11-01: 01:00–01:59 occurs once at UTC-4 and again at
  UTC-5). A job scheduled inside the overlap (e.g. 01:30) has two valid instants.

Foundation's `Calendar.date(from:)` resolves these on its own: a gap time is
mapped **forward by the transition amount** (02:30 → 03:30), and an overlap time
is mapped to one of its two occurrences — but **inconsistently across zones**
(America/New_York 01:30 → the first occurrence, UTC-4; Australia/Lord_Howe 01:45
→ the second occurrence, UTC+10). Neither behavior is safe to rely on, so the
library resolves both cases explicitly.

## Decision

The default policy is **cronie's rules** (the ROADMAP's "Fixed choices"):

- A time skipped by a spring-forward **runs once at the first valid minute after
  the gap** (the gap end). So a 02:30 job on a spring-forward day runs at 03:00.
- A repeated (fall-back) hour **runs once**, in its first occurrence. So a 01:30
  job on a fall-back day runs once, at the first 01:30.

The **other common behavior** is available as an option
(`DSTPolicy.shiftByTransition`): a skipped time runs at the wall time shifted by
the transition amount (02:30 → 03:30, what Foundation does by default), and a
repeated hour still runs once.

The policy is a parameter on the search, not a global: `next`/`previous`/
`upcoming` take an optional `dstPolicy` (default `.cronie`).

## Consequences

- `next`/`previous` must detect, for each candidate wall time, whether it falls
  in a gap (no valid instant) or an overlap (two valid instants), and apply the
  policy.
- Detection: build the wall time at each distinct UTC offset in effect around
  that local date (a transition happens at most once per day, so sampling across
  a day brackets both the pre- and post-transition offsets). A candidate instant
  is valid if the zone's offset there equals the offset that produced it.
- Exactly one valid candidate → the time is unambiguous. None → it is in a gap:
  `.cronie` snaps to the gap end (the first valid minute after it),
  `.shiftByTransition` keeps Foundation's forward-shift. Two → it is in an
  overlap: both policies run it once, at the first (earlier) occurrence.
- `docs/DST.md` documents both policies with worked examples, each of which is
  also a test.
