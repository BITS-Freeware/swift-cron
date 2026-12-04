# 0001 — Dialects are explicit, never guessed

## Context

The ROADMAP fixes three dialects (POSIX, Vixie/cronie, Quartz) and says they are
explicit options, never guessed. The public API must make the caller choose the
dialect, and the parser must not try to auto-detect which dialect an expression
uses (e.g. by counting fields), because the same text can be valid in more than
one dialect with different meaning.

## Decision

- `CronExpression` is created with an explicit `Dialect` (`.posix`, `.vixie`,
  `.quartz`). The throwing initializer `init(raw:dialect:)` is the only way to
  parse; there is no dialect-less parse.
- A convenience `init(raw:)` defaults to `.vixie` (the most common dialect and
  the one the croniter conformance cases use). It is a convenience, not a guess:
  it always parses as Vixie.
- The number of fields is fixed per dialect: POSIX and Vixie take exactly five
  (minute hour day-of-month month day-of-week); Quartz takes six or seven
  (second minute hour day-of-month month day-of-week [year]). A different count
  is an error that names the field count.

## Consequences

- Callers who want POSIX or Quartz must say so; a Quartz expression passed as
  Vixie fails to parse (six fields where five are expected) rather than being
  silently reinterpreted.
- The conformance harness parses every croniter case as `.vixie`.
