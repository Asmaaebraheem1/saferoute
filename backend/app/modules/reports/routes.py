"""Report endpoints."""

from __future__ import annotations

from flask import request
from flask_jwt_extended import get_jwt_identity, jwt_required
from flask_openapi3 import APIBlueprint, Tag
from pydantic import BaseModel

from app.core.responses import ok
from app.modules.reports import services

bp = APIBlueprint("reports", __name__, url_prefix="/api/v1/reports")


class AreaReportPath(BaseModel):
    area_id: int


def _locale() -> str:
    raw = (request.args.get("locale") or request.headers.get("X-Locale") or "en").lower()
    return raw if raw in {"en", "ar"} else "en"


@bp.get("/weekly", tags=[Tag(name="reports")], summary="Weekly digest")
@jwt_required()
def weekly():
    return ok(services.weekly(int(get_jwt_identity()), request.args.get("week_of"), _locale()))


@bp.get("/area/<int:area_id>", tags=[Tag(name="reports")], summary="Area report")
def area_report(path: AreaReportPath):
    year = request.args.get("year")
    try:
        year_value = int(year) if year not in (None, "") else None
    except ValueError:
        from app.core.errors import validation

        raise validation("year must be an integer") from None
    return ok(services.area_report(path.area_id, year_value, _locale()))
