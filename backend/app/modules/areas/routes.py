"""Area endpoints."""

from __future__ import annotations

from flask import request
from flask_openapi3 import APIBlueprint, Tag
from pydantic import BaseModel

from app.core.errors import validation
from app.core.pagination import page_args
from app.core.responses import ok
from app.modules.areas import services

bp = APIBlueprint("areas", __name__, url_prefix="/api/v1/areas")


class AreaPath(BaseModel):
    area_id: int


def _locale() -> str:
    locale = (request.args.get("locale") or request.headers.get("X-Locale") or "en").lower()
    return locale if locale in {"en", "ar"} else "en"


def _mode() -> str | None:
    mode = request.args.get("mode")
    if mode in (None, ""):
        return None
    mode = mode.lower()
    if mode not in services.MODES:
        raise validation(f"mode must be one of {', '.join(services.MODES)}")
    return mode


@bp.get("", tags=[Tag(name="areas")], summary="List areas")
def list_areas():
    page, per_page = page_args()
    items, meta = services.list_areas(
        request.args.get("q"), page, per_page, request.args.get("sort", "name"), _locale()
    )
    return ok(items, meta=meta)


@bp.get("/compare", tags=[Tag(name="areas")], summary="Compare two areas")
def compare():
    raw_a, raw_b = request.args.get("a"), request.args.get("b")
    try:
        a_id, b_id = int(raw_a), int(raw_b)
    except (TypeError, ValueError):
        raise validation("a and b must be area ids") from None
    if a_id == b_id:
        raise validation("pick two different areas")
    return ok(services.compare_areas(a_id, b_id, _locale(), _mode()))


@bp.get("/<int:area_id>", tags=[Tag(name="areas")], summary="Area detail with stats")
def area_detail(path: AreaPath):
    return ok(services.get_area(path.area_id, _locale(), _mode()))
