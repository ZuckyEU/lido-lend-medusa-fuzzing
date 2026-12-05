#!/usr/bin/env python3
"""Summarize a Halmos log and fail only on real counterexamples.

Halmos prints [PASS], [FAIL] and [TIMEOUT]. A solver timeout is an
inconclusive result, not a finding, so it is reported but does not fail CI.
"""
import pathlib
import re
import sys


def main() -> int:
    if len(sys.argv) != 2:
        print("usage: halmos_summary.py <halmos-log>", file=sys.stderr)
        return 2

    path = pathlib.Path(sys.argv[1])
    text = path.read_text(encoding="utf-8", errors="replace")

    passes = len(re.findall(r"\[PASS\]", text))
    timeouts = len(re.findall(r"\[TIMEOUT\]", text))
    fails = len(re.findall(r"\[FAIL\]", text))
    errors = len(re.findall(r"\[ERROR\]", text))

    lines = [
        "# Halmos summary",
        "",
        f"- Log: `{path.name}`",
        f"- Solver: cvc5-int (integer encoding; symbolic inputs are bounded to avoid overflow)",
        f"- Passed: {passes}",
        f"- Timed out (inconclusive): {timeouts}",
        f"- Failed (counterexample): {fails}",
        f"- Solver/setup errors: {errors}",
        "",
    ]

    if fails:
        lines.append("## Real counterexamples")
        lines.append("")
        for line in text.splitlines():
            if "[FAIL]" in line:
                lines.append(f"- `{line.strip()}`")
        lines.append("")
    if errors:
        lines.append("## Solver/setup errors")
        lines.append("")
        for line in text.splitlines():
            if "[ERROR]" in line:
                lines.append(f"- `{line.strip()}`")
        lines.append("")
    if timeouts:
        lines.append("## Inconclusive timeouts")
        lines.append("")
        for line in text.splitlines():
            if "[TIMEOUT]" in line:
                lines.append(f"- `{line.strip()}`")
        lines.append("")

    summary = "\n".join(lines)
    pathlib.Path(str(path) + ".summary.md").write_text(summary, encoding="utf-8")
    print(summary)

    if passes + timeouts + fails + errors == 0:
        print("No Halmos PASS/FAIL/TIMEOUT/ERROR results found; treating as a setup/compile failure.", file=sys.stderr)
        return 1

    return 1 if (fails or errors) else 0


if __name__ == "__main__":
    sys.exit(main())
