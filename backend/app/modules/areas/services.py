"""Area queries and the aggregate stats shown on the place screen."""

from __future__ import annotations

from sqlalchemy import func

from app.core.errors import not_found
from app.core.extensions import db
from app.core.pagination import paginate
from app.modules.areas.models import Area
from app.modules.collisions.models import Casualty, Collision
from app.modules.hotspots.models import Hotspot

MODES = ("car", "motorcycle", "bicycle", "walking")

# How each travel mode shows up in the collision tables. The Danish STATS19 export keeps
# severity, light, weather and casualty type, so a mode is "collisions that injured someone
# travelling that way" — car occupants, motorcyclists, cyclists or pedestrians.
MODE_CASUALTY_TYPES = {
    "car": ("car_occupant",),
    "motorcycle": ("motorcyclist",),
    "bicycle": ("cyclist",),
    "walking": ("pedestrian",),
}

WET_WEATHER = ("rain", "snow", "fog")
WET_SURFACE = ("wet", "snow", "flood")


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
    payloads = []
    for area in items:
        payload = area.to_api(locale)
        payload["stats"] = aggregate_stats(area.id)
        payloads.append(payload)
    return payloads, meta


def _condition_stats(area_id: int, *conditions) -> tuple[int, float]:
    total, ksi = (
        db.session.query(
            func.count(Collision.id),
            func.coalesce(func.sum(db.case((Collision.ksi.is_(True), 1), else_=0)), 0),
        )
        .filter(Collision.area_id == area_id, *conditions)
        .one()
    )
    total = int(total or 0)
    return total, round(int(ksi or 0) / total, 3) if total else 0.0


def aggregate_stats(area_id: int, mode: str | None = None) -> dict:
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
    dangerous = (
        Hotspot.query.filter(
            Hotspot.area_id == area_id,
            Hotspot.risk_index >= 35,
        ).count()
        if worst
        else 0
    )
    night_total, night_ksi_rate = _condition_stats(
        area_id, Collision.light_conditions != "daylight"
    )
    wet_total, wet_ksi_rate = _condition_stats(
        area_id,
        db.or_(
            Collision.weather_conditions.in_(WET_WEATHER),
            Collision.road_surface_conditions.in_(WET_SURFACE),
        ),
    )
    stats = {
        "collisions": total,
        "ksi_rate": round(ksi / total, 3) if total else 0.0,
        "night_collisions": night_total,
        "night_ksi_rate": night_ksi_rate,
        "rain_collisions": wet_total,
        "rain_ksi_rate": wet_ksi_rate,
        "dangerous_cells": int(dangerous),
        "worst_cell": worst.cell_id if worst else None,
        "worst_risk_index": round(worst.risk_index, 1) if worst else None,
        "last_year": int(last_year) if last_year else None,
    }
    if mode:
        casualty_types = MODE_CASUALTY_TYPES[mode]
        mode_total, mode_ksi_rate = _condition_stats(
            area_id,
            Collision.casualties.any(Casualty.casualty_type.in_(casualty_types)),
        )
        stats["mode"] = mode
        stats["mode_collisions"] = mode_total
        stats["mode_ksi_rate"] = mode_ksi_rate
    return stats


def _area_payload(area_id: int, locale: str, mode: str | None) -> dict:
    area = db.session.get(Area, area_id)
    if not area or not area.is_active:
        raise not_found("Area")
    payload = area.to_api(locale)
    payload["stats"] = aggregate_stats(area_id, mode)
    return payload


def get_area(area_id: int, locale: str, mode: str | None = None) -> dict:
    return _area_payload(area_id, locale, mode)


def compare_areas(a_id: int, b_id: int, locale: str, mode: str | None = None) -> dict:
    payload_a = _area_payload(a_id, locale, mode)
    payload_b = _area_payload(b_id, locale, mode)
    return {
        "a": payload_a,
        "b": payload_b,
        "verdict": _verdict(payload_a["stats"], payload_b["stats"], mode),
    }


def _verdict(stats_a: dict, stats_b: dict, mode: str | None = None) -> dict:
    basis = "mode_ksi_rate" if mode else "ksi_rate"
    rate_a = stats_a[basis]
    rate_b = stats_b[basis]
    if abs(rate_a - rate_b) < 0.02:
        safer = "similar"
    else:
        safer = "a" if rate_a < rate_b else "b"
    verdict = {
        "safer": safer,
        "difference": round(abs(rate_a - rate_b), 3),
        "basis": basis,
    }
    if mode:
        verdict["mode"] = mode
    return verdict
