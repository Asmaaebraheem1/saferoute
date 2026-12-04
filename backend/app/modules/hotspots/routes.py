"""Hotspot endpoints (GeoJSON for the map)."""

from __future__ import annotations

from flask import request
from flask_openapi3 import APIBlueprint, Tag
from pydantic import BaseModel

from app.core.errors import validation
from app.core.responses import ok
from app.modules.hotspots import services

bp = APIBlueprint("hotspots", __name__, url_prefix="/api/v1/hotspots")


class CellPath(BaseModel):
    cell_id: str


def _locale() -> str:
    locale = (request.args.get("locale") or request.headers.get("X-Locale") or "en").lower()
    return locale if locale in {"en", "ar"} else "en"


def _int_arg(name: str) -> int | None:
    raw = request.args.get(name)
    if raw in (None, ""):
        return None
    try:
        return int(raw)
    except ValueError:
        raise validation(f"{name} must be an integer") from None


@bp.get("", tags=[Tag(name="hotspots")], summary="Hotspot cells as GeoJSON")
def list_hotspots():
    min_risk = request.args.get("min_risk")
    try:
        min_risk_value = float(min_risk) if min_risk not in (None, "") else None
        limit = int(request.args.get("limit", 100))
    except ValueError:
        raise validation("min_risk and limit must be numbers") from None
    payload = services.list_features(
        year=_int_arg("year"),
        area_id=_int_arg("area_id"),
        min_risk=min_risk_value,
        bbox=request.args.get("bbox"),
        limit=limit,
        locale=_locale(),
    )
    return ok(payload)


@bp.get("/<string:cell_id>", tags=[Tag(name="hotspots")], summary="Cell detail")
def hotspot_detail(path: CellPath):
    return ok(services.get_cell(path.cell_id, _int_arg("year"), _locale()))


@bp.get("/<string:cell_id>/timeline", tags=[Tag(name="hotspots")], summary="Risk per year")
def hotspot_timeline(path: CellPath):
    return ok(services.timeline(path.cell_id, _locale()))
