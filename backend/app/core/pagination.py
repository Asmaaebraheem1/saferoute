"""Uniform page/per_page parsing with clamps."""

from __future__ import annotations

from flask import request

from app.core.errors import validation

MAX_PER_PAGE = 50


def page_args(default_per_page: int = 20) -> tuple[int, int]:
    raw_page = request.args.get("page", "1")
    raw_per = request.args.get("per_page", str(default_per_page))
    try:
        page = max(1, int(raw_page))
        per_page = max(1, min(MAX_PER_PAGE, int(raw_per)))
    except (TypeError, ValueError):
        raise validation("page and per_page must be integers") from None
    return page, per_page


def paginate(query, page: int, per_page: int) -> tuple[list, dict]:
    total = query.order_by(None).count()
    items = query.limit(per_page).offset((page - 1) * per_page).all()
    pages = (total + per_page - 1) // per_page if total else 0
    meta = {
        "page": page,
        "per_page": per_page,
        "total": total,
        "pages": pages,
    }
    return items, meta
