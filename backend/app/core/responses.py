"""Success envelopes: {"data": ...} and {"data": [...], "meta": {...}}."""

from __future__ import annotations

from typing import Any

from flask import jsonify


def ok(data: Any = None, status: int = 200, meta: dict | None = None):
    payload: dict[str, Any] = {"data": data}
    if meta is not None:
        payload["meta"] = meta
    response = jsonify(payload)
    response.status_code = status
    return response


def created(data: Any):
    return ok(data, 201)


def no_content():
    return "", 204


def paginated(items: list, meta: dict):
    return ok(items, meta=meta)
