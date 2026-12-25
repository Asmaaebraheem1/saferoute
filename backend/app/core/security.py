"""Password hashing and token fingerprints (no plaintext, ever)."""

from __future__ import annotations

import hashlib

from flask_jwt_extended import get_jwt_identity, verify_jwt_in_request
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


def optional_identity() -> int | None:
    """User id when a *valid* access token is attached, otherwise ``None``.

    Public endpoints (`/trips/plan`, `/predict`, `/ai/explain`, `/sos`) call this instead of
    ``verify_jwt_in_request(optional=True)``: flask-jwt-extended's ``optional=True`` only
    tolerates a *missing* header, so a stale or malformed bearer token turned a guest-allowed
    request into a 401/422. A bad token here simply means "treat the caller as a guest".
    """
    try:
        verify_jwt_in_request(optional=True)
        identity = get_jwt_identity()
    except Exception:
        return None
    if identity is None:
        return None
    try:
        return int(identity)
    except (TypeError, ValueError):
        return None


def validate_password(raw: str) -> list[str]:
    problems = []
    if len(raw or "") < 8:
        problems.append("at least 8 characters")
    if not any(c.isalpha() for c in raw or ""):
        problems.append("one letter")
    if not any(c.isdigit() for c in raw or ""):
        problems.append("one digit")
    return problems
