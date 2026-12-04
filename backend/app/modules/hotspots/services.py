"""Hotspot aggregation, GeoJSON export and queries."""

from __future__ import annotations

import json
from collections import Counter
from pathlib import Path

from sqlalchemy import func

from app.core.config import BASE_DIR
from app.core.db import utcnow
from app.core.errors import not_found, validation
from app.core.extensions import db
from app.modules.collisions.models import Collision
from app.modules.hotspots.grid import cell_id_for, cell_ring
from app.modules.hotspots.models import Hotspot

SEVERITY_WEIGHTS = {"slight": 1.0, "serious": 2.5, "fatal": 6.0}
CONDITION_LABELS = {
    "rain": ("wet road", "طريق مبلل"),
    "snow": ("snow", "ثلج"),
    "fog": ("fog", "ضباب"),
    "wind": ("strong wind", "رياح قوية"),
    "other": ("poor conditions", "ظروف سيئة"),
    "fine": ("clear weather", "طقس صافٍ"),
}


def rebuild(years: list[int] | None = None) -> dict:
    """Recompute every cell/period row from `collisions` (idempotent)."""
    query = db.session.query(
        Collision.cell_id,
        Collision.year,
        Collision.severity,
        func.count(Collision.id),
        func.min(Collision.latitude),
        func.max(Collision.latitude),
        func.min(Collision.longitude),
        func.max(Collision.longitude),
        func.avg(Collision.area_id),
    )
    if years:
        query = query.filter(Collision.year.in_(years))
    rows = query.group_by(Collision.cell_id, Collision.year, Collision.severity).all()

    buckets: dict[tuple[str, int], dict] = {}
    for cell_id, year, severity, count, lat_min, lat_max, lng_min, lng_max, area_avg in rows:
        key = (cell_id, int(year))
        bucket = buckets.setdefault(
            key,
            {
                "collision_count": 0,
                "ksi_count": 0,
                "raw": 0.0,
                "area_id": int(area_avg) if area_avg else None,
                "bounds": [lat_min, lng_min, lat_max, lng_max],
            },
        )
        bucket["collision_count"] += int(count)
        if severity in {"serious", "fatal"}:
            bucket["ksi_count"] += int(count)
        bucket["raw"] += SEVERITY_WEIGHTS.get(severity, 1.0) * int(count)

    per_year_max: dict[int, float] = {}
    for (_, year), bucket in buckets.items():
        per_year_max[year] = max(per_year_max.get(year, 0.0), bucket["raw"])

    previous: dict[str, dict[int, float]] = {}
    for (cell_id, year), bucket in buckets.items():
        previous.setdefault(cell_id, {})[year] = bucket["raw"]

    Hotspot.query.delete()
    written = 0
    ranked: dict[int, list[Hotspot]] = {}
    pending: list[Hotspot] = []

    for (cell_id, year), bucket in sorted(buckets.items()):
        maximum = per_year_max.get(year) or 1.0
        risk_index = round(min(100.0, bucket["raw"] / maximum * 100.0), 2)
        lat = (bucket["bounds"][0] + bucket["bounds"][2]) / 2
        lng = (bucket["bounds"][1] + bucket["bounds"][3]) / 2
        hour, day, condition = _modes(cell_id, year)
        trend = None
        past = previous.get(cell_id, {}).get(year - 1)
        if past is not None and per_year_max.get(year - 1):
            past_index = min(100.0, past / per_year_max[year - 1] * 100.0)
            trend = round(risk_index - past_index, 2)
        label_en, label_ar = CONDITION_LABELS.get(condition, (None, None))

        row = Hotspot(
            cell_id=cell_id,
            period_year=year,
            area_id=bucket["area_id"],
            center_lat=round(lat, 6),
            center_lng=round(lng, 6),
            boundary_geojson=json.dumps(cell_ring(cell_id)),
            collision_count=bucket["collision_count"],
            ksi_count=bucket["ksi_count"],
            risk_index=risk_index,
            top_hour=hour,
            top_day=day,
            top_condition_en=label_en,
            top_condition_ar=label_ar,
            trend_delta=trend,
            updated_at=utcnow(),
        )
        pending.append(row)
        ranked.setdefault(year, []).append(row)
        written += 1

    for _, items in ranked.items():
        for position, row in enumerate(sorted(items, key=lambda r: r.risk_index, reverse=True), 1):
            row.rank = position

    db.session.add_all(pending)
    db.session.commit()
    return {"cells": written, "years": sorted(per_year_max)}


def _modes(cell_id: str, year: int) -> tuple[int | None, int | None, str | None]:
    rows = (
        db.session.query(Collision.hour, Collision.day_of_week, Collision.weather_conditions)
        .filter(Collision.cell_id == cell_id, Collision.year == year)
        .all()
    )
    if not rows:
        return None, None, None
    hour = Counter(row[0] for row in rows).most_common(1)[0][0]
    day = Counter(row[1] for row in rows).most_common(1)[0][0]
    condition = Counter(row[2] for row in rows if row[2]).most_common(1)
    return hour, day, condition[0][0] if condition else None


def export_geojson(path: str | Path | None = None, year: int | None = None) -> Path:
    target = Path(path) if path else BASE_DIR / "data" / "hotspots.geojson"
    query = Hotspot.query if year is None else Hotspot.query.filter_by(period_year=year)
    features = [row.to_geojson_feature() for row in query.order_by(Hotspot.risk_index.desc()).all()]
    payload = {
        "type": "FeatureCollection",
        "generated_at": utcnow().isoformat(),
        "features": features,
    }
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(json.dumps(payload, ensure_ascii=False), encoding="utf-8")
    return target


def list_features(
    year: int | None,
    area_id: int | None,
    min_risk: float | None,
    bbox: str | None,
    limit: int,
    locale: str,
) -> dict:
    if year is None:
        latest = db.session.query(func.max(Hotspot.period_year)).scalar()
        year = int(latest) if latest else None
    query = Hotspot.query
    if year:
        query = query.filter(Hotspot.period_year == year)
    if area_id:
        query = query.filter(Hotspot.area_id == area_id)
    if min_risk is not None:
        query = query.filter(Hotspot.risk_index >= min_risk)
    if bbox:
        try:
            lat_min, lng_min, lat_max, lng_max = (float(part) for part in bbox.split(","))
        except ValueError:
            raise validation("bbox must be lat_min,lng_min,lat_max,lng_max") from None
        query = query.filter(
            Hotspot.center_lat >= lat_min,
            Hotspot.center_lat <= lat_max,
            Hotspot.center_lng >= lng_min,
            Hotspot.center_lng <= lng_max,
        )
    rows = query.order_by(Hotspot.risk_index.desc()).limit(max(1, min(500, limit))).all()
    return {
        "type": "FeatureCollection",
        "year": year,
        "count": len(rows),
        "features": [row.to_geojson_feature(locale) for row in rows],
    }


def get_cell(cell_id: str, year: int | None, locale: str) -> dict:
    query = Hotspot.query.filter_by(cell_id=cell_id)
    if year:
        query = query.filter_by(period_year=year)
    row = query.order_by(Hotspot.period_year.desc()).first()
    if not row:
        raise not_found("Hotspot cell")
    payload = row.to_api(locale)
    payload["boundary"] = json.loads(row.boundary_geojson) if row.boundary_geojson else None
    return payload


def timeline(cell_id: str, locale: str) -> dict:
    rows = Hotspot.query.filter_by(cell_id=cell_id).order_by(Hotspot.period_year.asc()).all()
    if not rows:
        raise not_found("Hotspot cell")
    return {
        "cell_id": cell_id,
        "points": [
            {
                "year": row.period_year,
                "risk_index": round(row.risk_index, 1),
                "risk_band": row.risk_band(),
                "collisions": row.collision_count,
                "ksi": row.ksi_count,
            }
            for row in rows
        ],
        "label": rows[-1].top_condition_ar if locale == "ar" else rows[-1].top_condition_en,
    }


def nearby(lat: float, lng: float, year: int | None = None, limit: int = 5) -> list[dict]:
    cell_id = cell_id_for(lat, lng)
    query = Hotspot.query.filter_by(cell_id=cell_id)
    if year:
        query = query.filter_by(period_year=year)
    rows = query.order_by(Hotspot.period_year.desc()).limit(limit).all()
    return [row.to_api() for row in rows]
