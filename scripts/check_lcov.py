"""Fail if lcov line coverage is below a threshold.

Usage: python check_lcov.py coverage/lcov.info 50
Exit code 0 = pass, 1 = fail / unreadable.
"""

from __future__ import annotations

import sys
from pathlib import Path


def main() -> int:
    if len(sys.argv) < 2:
        print("usage: python check_lcov.py <lcov.info> [min-percent]")
        return 1

    path = Path(sys.argv[1])
    threshold = float(sys.argv[2]) if len(sys.argv) > 2 else 50.0

    if not path.is_file():
        print(f"FAIL: {path} not found")
        return 1

    found = hit = 0
    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        if line.startswith("LF:"):
            found += int(line[3:].strip() or 0)
        elif line.startswith("LH:"):
            hit += int(line[3:].strip() or 0)

    if found == 0:
        print("FAIL: no LF records in lcov file")
        return 1

    percent = hit * 100.0 / found
    print(f"coverage: {percent:.2f}% ({hit}/{found} lines), minimum {threshold:.2f}%")
    if percent + 1e-9 < threshold:
        print("FAIL: coverage below threshold")
        return 1
    print("OK: coverage gate passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
