# 0006 — Descriptions are built from resolved value sets

## Context

M5 asks for a plain-English description of every expression the parser
accepts. The parser already normalizes each field into a set of matching
values (plus flags for bare `*`, `?`, and Quartz day forms). A description
could be built from the raw text (echoing `1-5` back as "1 to 5") or from
those resolved sets.

## Decision

`Describer` works from the *resolved* value sets, not the raw text. A set is
phrased as a range when it is contiguous, as a step when it is a clean
arithmetic progression of at least three values, and as a list otherwise.
This means `1-5` and `1,2,3,4,5` describe the same schedule, and `*/15`
describes "every 15 minutes" rather than echoing the step syntax.

Consequences:

- Descriptions are stable under equivalent rewrites of an expression.
- The describer is a pure function of the parsed `Schedule`, so it needs no
  access to the original string.
- Weekday and month names are looked up by value, so `MON-FRI` and `1-5`
  both read "Monday through Friday".
- The Vixie/POSIX day-of-month and day-of-week OR rule (decision 0002) is
  phrased with "or" when both fields are value-restricted; Quartz never
  mixes the two because its day forms are standalone.
- A bare-star hour is unrestricted (all 24 values are contiguous), so a
  stepped minute with a bare-star hour reads "every 15 minutes", not
  "between 00:00 and 23:59".
