# swift-cron

Cron schedules for Swift: parse cron expressions in the POSIX, Vixie and Quartz styles, explain them in plain English, and compute the next and previous run times in any time zone, with daylight saving time handled correctly. No dependencies. Works on macOS, iOS and Linux.

## Descriptions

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

These samples are pinned by `DescriptionTests.testReadmeSamples`, so the
README and the library can't drift apart.

Status: early development. See `ROADMAP.md` and `STATUS.md`. License: MIT.
