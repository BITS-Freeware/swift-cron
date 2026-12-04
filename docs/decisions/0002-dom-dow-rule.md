# 0002 — Day-of-month / day-of-week matching rule

## Context

Both Vixie/cronie and Quartz let a command's day be constrained by two fields,
day-of-month (dom) and day-of-week (dow), and the two dialects combine them
differently. The ROADMAP puts this rule in M1 (parsing), so the parsed model
must capture it.

## Decision

- **Vixie/cronie OR rule** (cronie `crontab(5)`): "If both fields are
  restricted (i.e., aren't `*`), the command will be run when either field
  matches the current time." A field is *restricted* iff it is not a bare `*`.
  So `1,15` and `*/2` and `1-5` are restricted; only the literal `*` is not.
  When both dom and dow are restricted, a day matches if dom matches OR dow
  matches. If either is `*`, only the other field is used.
- **Quartz**: one of dom or dow must be `?` (meaning "no specific value"). The
  other field is the one that is used; there is no OR rule. If neither is `?`,
  or both are `?`, parsing fails.
- **Sunday is 0 or 7** in the dow field (both dialects). A dow value of 7 is
  normalized to 0. The allowed dow range is 0–7.

## Consequences

- The parsed model stores, for dom and dow, the set of matching values plus a
  flag for whether the field was a bare `*` (Vixie) or `?` (Quartz), so M2 can
  apply the correct rule.
- `0 0 1,15 * 1` (Vixie) runs at 00:00 on the 1st and 15th of each month AND
  every Monday.
