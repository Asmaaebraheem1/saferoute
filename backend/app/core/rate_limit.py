"""In-process fixed-window limiter (single process; documented limitation)."""

from __future__ import annotations

import threading
import time
from collections import defaultdict, deque

from flask import request
from flask_jwt_extended import get_jwt_identity, verify_jwt_in_request

from app.core.errors import ApiError


class RateLimiter:
    def __init__(self) -> None:
        self._hits: dict[str, deque] = defaultdict(deque)
        self._lock = threading.Lock()

    def hit(self, key: str, limit: int, window_seconds: int) -> None:
        if limit <= 0:
            return
        now = time.monotonic()
        with self._lock:
            bucket = self._hits[key]
            while bucket and now - bucket[0] > window_seconds:
                bucket.popleft()
            if len(bucket) >= limit:
                retry = int(window_seconds - (now - bucket[0])) + 1
                raise ApiError(
                    "rate_limited",
                    "Too many requests. Try again shortly.",
                    429,
                    {"limit": limit, "window_seconds": window_seconds},
                    headers={"Retry-After": str(max(1, retry))},
                )
            bucket.append(now)

    def reset(self) -> None:
        with self._lock:
            self._hits.clear()


limiter = RateLimiter()


def identity_key(prefix: str) -> str:
    """user id when authenticated, otherwise the client IP."""
    try:
        verify_jwt_in_request(optional=True)
        identity = get_jwt_identity()
    except Exception:  # invalid token -> treat as guest, the route will 401 if it needs auth
        identity = None
    if identity:
        return f"{prefix}:user:{identity}"
    return f"{prefix}:ip:{request.remote_addr or 'unknown'}"
