#!/usr/bin/env python3
"""Convert croniter's next/previous time test cases into JSON for swift-cron.

This is a one-shot conversion tool, kept so the conversion can be redone when
croniter changes. It reads croniter's hand-written unittest methods, extracts
each (expression, base, direction) triple, and uses croniter itself as the
oracle to compute the expected next/previous time. The result is written to
Tests/Conformance/croniter/cases.json plus a SOURCE.md naming the upstream
commit and license.

Requirements to re-run:
  - a clone of https://github.com/kiorky/croniter.git (path passed as arg 1)
  - croniter importable in the Python environment (arg 2, optional venv)

Usage:
  python3 convert_croniter.py <path-to-croniter-checkout> <output-dir>
"""
import json
import re
import sys
from datetime import datetime

import croniter
from croniter import croniter as croniter_cls


def parse_dt(text):
    """Parse a datetime(...) literal's arguments into a datetime."""
    # datetime(2010, 1, 23, 12, 18) or datetime(2010, 1, 23, 12, 18, 30)
    args = [a.strip() for a in text.split(",")]
    # drop keyword args we don't model (tzinfo, microsecond)
    vals = []
    for a in args:
        if "=" in a:
            continue
        a = a.strip()
        if not re.fullmatch(r"-?\d+", a):
            # Non-integer arg (e.g. datetime.now(), a variable): can't model.
            return None
        vals.append(int(a))
    while len(vals) < 6:
        vals.append(0)
    return datetime(*vals[:6])


def extract_methods(src):
    """Split the test file into (name, body) pairs."""
    parts = re.split(r"\n    def (test_\w+)\(", src)
    out = []
    for i in range(1, len(parts), 2):
        out.append((parts[i], parts[i + 1]))
    return out


def find_base(body):
    """Resolve the base datetime passed to croniter. Returns datetime or None."""
    # Direct: base = datetime(...)
    m = re.search(r"base\s*=\s*datetime\(([^)]*)\)", body)
    if m:
        return parse_dt(m.group(1))
    # start = datetime(...)
    m = re.search(r"start\s*=\s*datetime\(([^)]*)\)", body)
    if m:
        return parse_dt(m.group(1))
    # now = datetime(...)
    m = re.search(r"now\s*=\s*datetime\(([^)]*)\)", body)
    if m:
        return parse_dt(m.group(1))
    return None


def _balanced_call(text, start):
    """Given index of '(' in text, return the text up to and including the
    matching ')' (balanced scan). Returns None if unbalanced."""
    depth = 0
    for i in range(start, len(text)):
        c = text[i]
        if c == "(":
            depth += 1
        elif c == ")":
            depth -= 1
            if depth == 0:
                return text[start : i + 1]
    return None


def find_croniter_construction(body):
    """Return (expression, base_arg_text) for the first croniter(...) call."""
    m = re.search(r"croniter\(", body)
    if not m:
        return None
    call = _balanced_call(body, m.end() - 1)
    if not call:
        return None
    inner = call[1:-1]  # strip outer parens
    # Split off the first quoted argument (the expression).
    qm = re.match(r"\s*[\"']([^\"']*)[\"']\s*,\s*(.*)$", inner, re.S)
    if not qm:
        return None
    return qm.group(1), qm.group(2).strip()


def resolve_base(base_arg, body):
    """Resolve the base argument (a variable or inline datetime) to a datetime."""
    # Strip a start_time= keyword if present.
    arg = base_arg
    m = re.search(r"start_time\s*=\s*(.+)$", arg, re.S)
    if m:
        arg = m.group(1).strip()
    # Inline datetime(...) anywhere in the argument.
    dm = re.search(r"datetime\(", arg)
    if dm:
        call = _balanced_call(arg, dm.end() - 1)
        if call:
            return parse_dt(call[1:-1])
    # It's a variable name; find its assignment.
    var = re.split(r"[,(]", arg)[0].strip()
    m = re.search(re.escape(var) + r"\s*=\s*datetime\(", body)
    if m:
        call = _balanced_call(body, m.end() - 1)
        if call:
            return parse_dt(call[1:-1])
    return None


def direction_of(body):
    """Return 'next' or 'prev' based on the first get_next/get_prev call."""
    nxt = body.find("get_next")
    prv = body.find("get_prev")
    if prv != -1 and (nxt == -1 or prv < nxt):
        return "prev"
    return "next"


def main():
    if len(sys.argv) < 3:
        print(__doc__)
        sys.exit(2)
    checkout = sys.argv[1]
    outdir = sys.argv[2]
    src = open(checkout + "/src/croniter/tests/test_croniter.py").read()

    cases = []
    seen = set()
    for name, body in extract_methods(src):
        construction = find_croniter_construction(body)
        if not construction:
            continue
        expr, base_arg = construction
        base = resolve_base(base_arg, body)
        if base is None:
            continue
        direction = direction_of(body)
        # Use croniter as the oracle to compute the expected result.
        try:
            itr = croniter_cls(expr, base)
            if direction == "next":
                expected = itr.get_next(datetime)
            else:
                expected = itr.get_prev(datetime)
        except Exception:
            continue
        key = (expr, base.isoformat(), direction)
        if key in seen:
            continue
        seen.add(key)
        cases.append(
            {
                "id": name,
                "expression": expr,
                "base": base.isoformat(),
                "direction": direction,
                "expected": expected.isoformat(),
                "source": "test_croniter.py::" + name,
            }
        )

    cases.sort(key=lambda c: (c["id"], c["expression"]))
    import os

    os.makedirs(outdir, exist_ok=True)
    with open(outdir + "/cases.json", "w") as f:
        json.dump(cases, f, indent=2)
        f.write("\n")
    print("wrote %d cases to %s/cases.json" % (len(cases), outdir))


if __name__ == "__main__":
    main()
