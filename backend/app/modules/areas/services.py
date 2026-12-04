"""Area queries and the aggregate stats shown on the place screen."""

from __future__ import annotations

from sqlalchemy import func

from app.core.errors import not_found
from app.core.extensions import db
from app.core.pagination import paginate
from app.modules.areas.models import Area
from app.modules.collisions.models import Collision
from app.modules.hotspots.models import Hotspot


def list_areas(q: str | None, page: int, per_page: int, sort: str, locale: str):
    query = Area.query.filter(Area.is_active.is_(True))
    if q:
        needle = f"%{q.strip().lower()}%"
        query = query.filter(
            db.or_(
                func.lower(Area.name_en).like(needle),
                func.lower(Area.name_ar).like(needle),
                func.lower(Area.code).like(needle),
                func.lower(Area.region_en).like(needle),
            )
        )
    if sort == "risk":
        query = (
            query.outerjoin(Collision, Collision.area_id == Area.id)
            .group_by(Area.id)
            .order_by(func.count(Collision.id).desc())
        )
    else:
        query = query.order_by(Area.name_en.asc())
    items, meta = paginate(query, page, per_page)
    return [area.to_api(locale) for area in items], meta


def aggregate_stats(area_id: int) -> dict:
    rows = (
        db.session.query(
            func.count(Collision.id),
            func.sum(db.case((Collision.ksi.is_(True), 1), else_=0)),
            func.max(Collision.year),
        )
        .filter(Collision.area_id == area_id)
        .one()
    )
    total, ksi, last_year = rows
    total = int(total or 0)
    ksi = int(ksi or 0)
    worst = Hotspot.query.filter_by(area_id=area_id).order_by(Hotspot.risk_index.desc()).first()
    return {
        "collisions": total,
        "ksi_rate": round(ksi / total, 3) if total else 0.0,
        "worst_cell": worst.cell_id if worst else None,
        "worst_risk_index": round(worst.risk_index, 1) if worst else None,
        "last_year": int(last_year) if last_year else None,
    }


def get_area(area_id: int, locale: str) -> dict:
    area = db.session.get(Area, area_id)
    if not area or not area.is_active:
        raise not_found("Area")
    payload = area.to_api(locale)
    payload["stats"] = aggregate_stats(area_id)
    return payload


def compare_areas(a_id: int, b_id: int, locale: str) -> dict:
    return {
        "a": get_area(a_id, locale),
        "b": get_area(b_id, locale),
        "verdict": _verdict(aggregate_stats(a_id), aggregate_stats(b_id)),
    }


def _verdict(stats_a: dict, stats_b: dict) -> dict:
    rate_a = stats_a["ksi_rate"]
    rate_b = stats_b["ksi_rate"]
    if abs(rate_a - rate_b) < 0.02:
        safer = "similar"
    else:
        safer = "a" if rate_a < rate_b else "b"
    return {
        "safer": safer,
        "difference": round(abs(rate_a - rate_b), 3),
        "basis": "ksi_rate",
    }
