# 0003 — Day-of-week numbering per dialect

## Context

The ROADMAP's fixed choices say "Sunday as 0 or 7". That is the POSIX/Vixie
convention. Quartz's `CronExpression` documentation numbers day-of-week 1–7
and notes "(1 or 7 = Sunday)", which is a known ambiguity. The two dialects
must not be forced onto one numbering, or a Quartz expression would be
misread.

## Decision

- **POSIX and Vixie/cronie**: day-of-week is 0–7, where both 0 and 7 mean
  Sunday. A value of 7 is normalized to 0 in the parsed model.
- **Quartz**: day-of-week is 1–7, where 1 = Sunday and 7 = Saturday. Names
  `SUN`–`SAT` are accepted and map to 1–7. The Quartz documentation note
  "(1 or 7 = Sunday)" is ambiguous; how Quartz actually treats a literal `7`
  (Saturday vs. a Sunday alias) is resolved in M4 against the Quartz
  documentation examples, not assumed here. For M1 the field is parsed and
  stored as 1–7 without normalization.

## Consequences

- `0 0 * * 7` (Vixie) means "Sunday at 00:00" (7 normalized to 0).
- `0 0 0 ? * 1` (Quartz) means "Sunday at 00:00" (1 = Sunday).
- The conformance cases are all Vixie, so they exercise the 0–7 convention.
