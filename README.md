# swift-cron

Cron schedules for Swift: parse cron expressions in the POSIX, Vixie and Quartz styles, explain them in plain English, and compute the next and previous run times in any time zone, with daylight saving time handled correctly. No dependencies. Works on macOS, iOS and Linux.

## API

### Parsing

Create an expression with the throwing initializer, which parses the raw text in an explicit dialect:

```swift
import Cron

let expr = try CronExpression(raw: "0 9 * * 1-5", dialect: .vixie)
```

The three dialects are `Dialect.posix`, `Dialect.vixie` and `Dialect.quartz`. They are explicit options, never guessed: the same text can be valid in one dialect and invalid in another, so you always say which one you mean.

Invalid input throws `CronError.invalidExpression(field:position:reason:)`, which names the field index (0-based) and the character position of the first problem:

```swift
do {
    _ = try CronExpression(raw: "61 * * * *", dialect: .vixie)
} catch CronError.invalidExpression(let field, let position, let reason) {
    // field == 0, position == 0,
    // reason == "value 61 is out of range 0-59 in minute field"
}
```

A non-throwing `init(raw:)` parses as Vixie and traps on invalid input; it is a convenience for known-good strings. Prefer the throwing initializer in library code.

### Next and previous times

Compute the next or previous matching time after or before a reference date, in a given time zone:

```swift
let tz = TimeZone(identifier: "UTC")!
let ref = Date(timeIntervalSince1970: 1_767_657_600) // 2026-01-06T00:00:00Z

let expr = try CronExpression(raw: "0 9 * * 1-5", dialect: .vixie)
let next = try expr.next(after: ref, in: tz)      // 2026-01-06T09:00:00Z
let prev = try expr.previous(before: ref, in: tz)  // 2026-01-05T09:00:00Z
```

Both take an optional `dstPolicy` (default `.cronie`) that controls how a match that falls on a time the clock skips or repeats during a daylight-saving transition is handled.

For a run of upcoming times, use `upcoming(after:in:count:)`, a lazy sequence that yields at most `count` times:

```swift
let nextThree = Array(expr.upcoming(after: ref, in: tz, count: 3))
// [2026-01-06T09:00:00Z, 2026-01-07T09:00:00Z, 2026-01-08T09:00:00Z]
```

### Descriptions

Every parsed expression has a plain-English `description`:

```swift
try CronExpression(raw: "0 9 * * 1-5", dialect: .vixie).description
// "At 09:00 every Monday through Friday"

try CronExpression(raw: "*/15 * * * *", dialect: .vixie).description
// "Every 15 minutes"

try CronExpression(raw: "0 */15 8-17 ? * *", dialect: .quartz).description
// "Every 15 minutes, between 08:00 and 17:59"

try CronExpression(raw: "0 0 1 * *", dialect: .vixie).description
// "At 00:00 on day 1 of the month"

try CronExpression(raw: "0 0 9 ? * 6#3", dialect: .quartz).description
// "At 09:00:00 on the 3rd Friday of the month"

try CronExpression(raw: "@hourly", dialect: .vixie).description
// "Every hour"
```

The description is built from the parser's *resolved* value sets, so `1-5` and `1,2,3,4,5` describe the same schedule, and `*/15` reads "every 15 minutes".

The description samples and the next/previous values above are pinned by tests
(`DescriptionTests.testReadmeSamples` and `ApiGuideTests.testReadmeNextPrevious`),
so the README and the library can't drift apart.

Status: early development. See `ROADMAP.md` and `STATUS.md`. License: MIT.
