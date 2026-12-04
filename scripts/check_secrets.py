"""Scan the repository for obvious secrets. Never prints the secret itself.

Usage: python check_secrets.py [root]
Exit code 1 when a pattern is found.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

SKIP_DIRS = {
    ".git",
    ".venv",
    "venv",
    "node_modules",
    "build",
    "dist",
    "coverage",
    ".dart_tool",
    "htmlcov",
    "__pycache__",
    ".pytest_cache",
}

# Real secret shapes; the literal prefixes alone are not reported.
PATTERNS = [
    ("openrouter-key", re.compile(r"sk-or-v1-[0-9a-fA-F]{32,}")),
    ("github-token", re.compile(r"ghp_[A-Za-z0-9]{20,}")),
    ("github-pat", re.compile(r"github_pat_[A-Za-z0-9_]{20,}")),
    ("aws-access-key", re.compile(r"AKIA[0-9A-Z]{16}")),
    ("private-key", re.compile(r"-----BEGIN (RSA )?PRIVATE KEY-----")),
]

TEXT_SUFFIXES = {
    ".py", ".dart", ".yaml", ".yml", ".json", ".md", ".txt", ".env",
    ".example", ".ini", ".cfg", ".toml", ".sql", ".html", ".css", ".js",
    ".sh", ".cmd", ".bat", ".gitignore",
}


def is_text(path: Path) -> bool:
    return path.suffix.lower() in TEXT_SUFFIXES or path.name in {
        ".env", ".env.example", ".gitignore", "Dockerfile",
    }


def main() -> int:
    root = Path(sys.argv[1] if len(sys.argv) > 1 else ".")
    hits: list[tuple[str, Path, int]] = []

    for path in root.rglob("*"):
        if not path.is_file():
            continue
        if any(part in SKIP_DIRS for part in path.parts):
            continue
        if not is_text(path):
            continue
        try:
            lines = path.read_text(encoding="utf-8", errors="ignore").splitlines()
        except OSError:
            continue
        for number, line in enumerate(lines, 1):
            for label, pattern in PATTERNS:
                if pattern.search(line):
                    hits.append((label, path, number))

    if not hits:
        print("OK: no obvious secrets found")
        return 0

    print(f"FAIL: {len(hits)} potential secret(s) found:")
    for label, path, number in hits:
        print(f"  - {label}: {path}:{number}")
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
