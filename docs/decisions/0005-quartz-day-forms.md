# 0005 — Quartz day forms, seconds and years

## Context

Quartz (Apache Commons Scheduler) extends the classic five-field cron with a
seconds field, an optional year field, a `?` placeholder, and three special
day forms: `L` (last), `W` (nearest weekday) and `#` (nth weekday). The
Quartz `CronExpression` documentation is the oracle.

The library already had a day-matching rule for Vixie/POSIX (decision 0002:
day-of-month OR day-of-week). Quartz needs a different rule: exactly one of
day-of-month and day-of-week must be `?`, and the other field names the day —
either a plain value or a day form.

## Decision

- **Field count.** Quartz accepts 6 or 7 fields. The 7th is the year. A 6-field
  Quartz expression has no year and matches every year in the horizon.
- **`?`.** Exactly one of day-of-month and day-of-week must be `?`. The other
  holds a plain value or a day form. `?` is rejected in every other field and
  in the Vixie/POSIX dialects.
- **Day forms.** Recognized as whole-field tokens before generic value
  parsing; they cannot mix with ranges, lists or steps.
  - `L` (day-of-month): the last day of the month.
  - `L-n` (day-of-month): `n` days before the last day.
  - `nW` (day-of-month): the nearest weekday to day `n` (Saturday → Friday,
    Sunday → Monday; a weekday is returned unchanged).
  - `LW` (day-of-month): the last weekday (Monday–Friday) of the month.
  - `n#m` (day-of-week): the `m`-th occurrence of weekday `n` in the month.
  - `nL` (day-of-week): the last occurrence of weekday `n` in the month.
  - Day-of-week numbers are 1 = Sunday … 7 = Saturday (matching Foundation's
    `Calendar.Component.weekday`), per decision 0003.
- **Unsatisfiable forms.** A form that cannot be satisfied in a given month
  (for example the 5th Saturday of a month with only four Saturdays) resolves
  to no day, so the searcher skips that month. It never loops.
- **Seconds.** Quartz carries a parsed seconds field. Vixie and POSIX have no
  seconds field, so their seconds set is `[0]` and a match lands at the top of
  the minute. `next` floors at `ref.second + 1` (strictly after) and `previous`
  ceils at `ref.second - 1` (strictly before), with full carry/borrow.
- **Years.** A Quartz year field restricts matching to those years. The
  horizon is the year range when present, else ±400 years around the
  reference.

## Consequences

- `matchesDay` branches on the dialect: Quartz resolves the day form to a
  concrete day-of-month and compares; Vixie/POSIX use the OR rule.
- `next`/`previous`/`firstTime`/`lastTime`/`make` all thread a seconds value.
- The Quartz day-of-week comparison uses the 1-based Foundation weekday, not a
  0-based value, because Quartz's numbering matches Foundation exactly.
