#!/bin/sh
# check.sh — runs exactly what CI runs.
#
# Usage:
#   scripts/check.sh          full check (build + all tests + benchmark)
#   scripts/check.sh --quick  quick check (build + tests, no benchmark)
#
# The benchmark (M6) is skipped in quick mode so the fast loop stays fast;
# the fuzz test is part of `swift test` and runs in both modes.
set -eu

cd "$(dirname "$0")/.."

QUICK=0
for arg in "$@"; do
    case "$arg" in
        --quick) QUICK=1 ;;
        *) echo "unknown option: $arg" >&2; exit 2 ;;
    esac
done

echo "== swift build =="
swift build

echo "== swift test =="
swift test

if [ "$QUICK" -eq 0 ]; then
    echo "== benchmark (release) =="
    swift run -c release CronBench
fi

echo "check.sh: OK"
