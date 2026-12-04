#!/bin/sh
# check.sh — runs exactly what CI runs.
#
# Usage:
#   scripts/check.sh          full check (build + all tests)
#   scripts/check.sh --quick  quick check (build + tests, no benchmark/fuzz)
#
# The quick/full split is a no-op until M6 adds the benchmark and fuzz test;
# the flag exists now so the interface is stable.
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

echo "check.sh: OK"
