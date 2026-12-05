import XCTest
import Cron

/// M6 safety test: every input string either parses or fails with a
/// `CronError`. It must never crash (trap) or hang. The input is generated
/// from a fixed seed, so the run is deterministic and the same strings are
/// tested on every machine and in CI.
///
/// "Never hangs" is guaranteed structurally — the parser's loops are all
/// bounded by field ranges and the input length — and this test proves it
/// empirically by completing in bounded time.
final class FuzzTests: XCTestCase {
    /// SplitMix64: a small, fast, seedable PRNG so the fuzz corpus is
    /// reproducible across runs and platforms.
    private struct SplitMix64: RandomNumberGenerator {
        private var state: UInt64
        init(seed: UInt64) { state = seed }
        mutating func next() -> UInt64 {
            state &+= 0x9E3779B97F4A7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
            z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
            return z ^ (z >> 31)
        }
    }

    // The alphabet of characters that appear in real cron expressions plus
    // a few that do not, so invalid input is exercised too.
    private let alphabet: [Character] = Array(
        "0123456789*,-/ ?LW#.@:AaBbCcDdEeFfGgHhIiJjKkLlMmNnOoPpQqRrSsTtUuVvWwXxYyZz"
    )

    private func randomStrings(seed: UInt64, count: Int, maxLen: Int) -> [String] {
        var rng = SplitMix64(seed: seed)
        var out: [String] = []
        out.reserveCapacity(count)
        for _ in 0..<count {
            let len = Int(rng.next() % UInt64(maxLen + 1))
            var s = ""
            s.reserveCapacity(len)
            for _ in 0..<len {
                s.append(alphabet[Int(rng.next() % UInt64(alphabet.count))])
            }
            out.append(s)
        }
        return out
    }

    /// Every random string parses or throws a `CronError` — in both dialects.
    /// A trap would crash the test process; a hang would time out CI.
    func testFuzzParseNeverCrashesOrHangs() {
        let strings = randomStrings(seed: 0xC0FFEE, count: 20_000, maxLen: 40)
        for s in strings {
            for dialect in [Dialect.vixie, Dialect.quartz, Dialect.posix] {
                do {
                    _ = try CronExpression(raw: s, dialect: dialect)
                } catch let e as CronError {
                    // Expected: the input is invalid.
                    _ = e
                } catch {
                    XCTFail("unexpected error type for \(s.debugDescription): \(error)")
                }
            }
        }
    }

    /// A few hand-picked pathological strings: empty, all stars, all digits,
    /// deep nesting of separators, and the longest single field.
    func testFuzzHandPickedPathological() {
        let cases = [
            "",
            " ",
            "   ",
            String(repeating: "*", count: 200),
            String(repeating: "0", count: 200),
            String(repeating: ",", count: 200),
            String(repeating: "-", count: 200),
            String(repeating: "/", count: 200),
            String(repeating: "1,", count: 100),
            "0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0",
            "*/1/2/3/4/5/6/7/8/9 * * * *",
            "1-2-3-4-5-6 * * * *",
            "1,1,1,1,1,1,1,1,1,1 * * * *",
            "99999999999999999999 * * * *",
        ]
        for s in cases {
            for dialect in [Dialect.vixie, Dialect.quartz, Dialect.posix] {
                do {
                    _ = try CronExpression(raw: s, dialect: dialect)
                } catch let e as CronError {
                    _ = e
                } catch {
                    XCTFail("unexpected error type for \(s.debugDescription): \(error)")
                }
            }
        }
    }
}
