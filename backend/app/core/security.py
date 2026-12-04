"""Password hashing and token fingerprints (no plaintext, ever)."""

from __future__ import annotations

import hashlib

from werkzeug.security import check_password_hash, generate_password_hash


def hash_password(raw: str) -> str:
    return generate_password_hash(raw)


def verify_password(raw: str, hashed: str) -> bool:
    try:
        return check_password_hash(hashed, raw)
    except (ValueError, TypeError):
        return False


def fingerprint(token: str) -> str:
    """sha256 of a refresh token - the raw token is never stored."""
    return hashlib.sha256(token.encode("utf-8")).hexdigest()


def validate_password(raw: str) -> list[str]:
    problems = []
    if len(raw or "") < 8:
        problems.append("at least 8 characters")
    if not any(c.isalpha() for c in raw or ""):
        problems.append("one letter")
    if not any(c.isdigit() for c in raw or ""):
        problems.append("one digit")
    return problems
