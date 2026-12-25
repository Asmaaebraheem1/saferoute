"""Deterministic route generator (no external routing provider in v1).

Two candidates are produced from the straight line between origin and destination:
`safest` bends away from the worst cells, `alternative` is the direct line.

Route risk combines the two halves of the product question:

* **where** — `hotspot_risk`: severity index of the hotspot cells the line passes through
  (severity-weighted historical clustering, 0-100);
* **now** — `condition_risk`: the served ML artifact scored at the destination for the trip's
  hour / day / month / transport mode, with the forecast filling the weather, light and road
  surface when the request leaves them empty (0-100, `ksi_probability * 100`).

Documented rule: `risk_score = 0.6 * hotspot_risk + 0.4 * condition_risk`, clamped to 100.
When the request carries no time (`hour`), the route falls back to the hotspot index alone.
"""

from __future__ import annotations

import math
from datetime import datetime

from app.modules.hotspots.grid import cell_id_for
from app.modules.hotspots.models import Hotspot

SPEED_KMH = {"car": 30.0, "motorcycle": 28.0, "bicycle": 14.0, "walking": 4.8}
SAMPLES = 24
HOTSPOT_WEIGHT = 0.6
CONDITION_WEIGHT = 0.4


def haversine_km(lat1: float, lng1: float, lat2: float, lng2: float) -> float:
    radius = 6371.0
    d_lat = math.radians(lat2 - lat1)
    d_lng = math.radians(lng2 - lng1)
    a = (
        math.sin(d_lat / 2) ** 2
        + math.cos(math.radians(lat1)) * math.cos(math.radians(lat2)) * math.sin(d_lng / 2) ** 2
    )
    return 2 * radius * math.asin(math.sqrt(a))


def _line(
    origin: dict, destination: dict, bend: float, samples: int = SAMPLES
) -> list[tuple[float, float]]:
    d_lat = destination["lat"] - origin["lat"]
    d_lng = destination["lng"] - origin["lng"]
    length = math.hypot(d_lat, d_lng) or 1e-9
    # perpendicular offset, scaled by the segment length
    perp = (-d_lng / length, d_lat / length)
    points = []
    for index in range(samples + 1):
        t = index / samples
        offset = bend * math.sin(math.pi * t) * length * 0.18
        points.append(
            (
                round(origin["lat"] + d_lat * t + perp[0] * offset, 6),
                round(origin["lng"] + d_lng * t + perp[1] * offset, 6),
            )
        )
    return points


def _risk(points: list[tuple[float, float]], year: int | None) -> tuple[float, list[str], dict]:
    cells: list[str] = []
    seen: dict[str, float] = {}
    for lat, lng in points:
        cell_id = cell_id_for(lat, lng)
        if cell_id in seen:
            continue
        query = Hotspot.query.filter_by(cell_id=cell_id)
        if year:
            query = query.filter_by(period_year=year)
        row = query.order_by(Hotspot.period_year.desc()).first()
        seen[cell_id] = row.risk_index if row else 0.0
        if row and row.risk_index >= 35:
            cells.append(cell_id)

    values = [value for value in seen.values() if value > 0]
    if not values:
        return 12.0, [], {"cells": len(seen), "worst": 0.0}
    mean = sum(values) / len(values)
    worst = max(values)
    score = round(min(100.0, 0.55 * worst + 0.45 * mean), 1)
    return score, cells[:8], {"cells": len(seen), "worst": round(worst, 1)}


def _length_km(points: list[tuple[float, float]]) -> float:
    return sum(
        haversine_km(points[i][0], points[i][1], points[i + 1][0], points[i + 1][1])
        for i in range(len(points) - 1)
    )


def _condition_result(
    origin: dict,
    destination: dict,
    transport_mode: str,
    conditions: dict | None,
    when: str | None,
) -> dict | None:
    """Score the trip's current conditions with the served artifact, or None without a time."""
    if not conditions or conditions.get("hour") is None:
        return None
    from app.modules.predict import services as predict_services

    payload: dict = {
        "hour": conditions.get("hour"),
        "day_of_week": conditions.get("day_of_week"),
        "month": conditions.get("month"),
        "transport_mode": transport_mode,
        "age_band": conditions.get("age_band") or "25-34",
        "road_type": conditions.get("road_type") or "single_carriageway",
    }
    for optional in ("junction_detail", "speed_limit"):
        if conditions.get(optional) is not None:
            payload[optional] = conditions[optional]
    payload = {key: value for key, value in payload.items() if value is not None}
    if payload.get("day_of_week") is None:
        payload["day_of_week"] = datetime.utcnow().isoweekday()
    if payload.get("month") is None:
        payload["month"] = datetime.utcnow().month

    date = when[:10] if isinstance(when, str) and len(when) >= 10 else None
    try:
        result = predict_services.condition_preview(
            destination["lat"], destination["lng"], payload, date=date
        )
    except Exception:  # noqa: BLE001 - a forecast hiccup must not fail the route plan
        result = None
    return result or None


def plan(
    origin: dict,
    destination: dict,
    transport_mode: str,
    year: int | None = None,
    conditions: dict | None = None,
    when: str | None = None,
) -> dict:
    from app.modules.predict.engine import risk_band

    condition = _condition_result(origin, destination, transport_mode, conditions, when)
    condition_risk = float(condition["risk_score"]) if condition else None

    candidates = [
        ("safest", _line(origin, destination, bend=1.0)),
        ("alternative", _line(origin, destination, bend=-0.35)),
    ]
    routes = []
    for label, points in candidates:
        distance = round(_length_km(points), 2)
        hotspot_score, hotspots, detail = _risk(points, year)
        if condition_risk is None:
            score = hotspot_score
        else:
            score = round(
                min(100.0, HOTSPOT_WEIGHT * hotspot_score + CONDITION_WEIGHT * condition_risk), 1
            )
        speed = SPEED_KMH.get(transport_mode, 30.0)
        routes.append(
            {
                "label": label,
                "risk_score": score,
                "risk_band": risk_band(score),
                "hotspot_risk": hotspot_score,
                "condition_risk": round(condition_risk, 1) if condition_risk is not None else None,
                "distance_km": distance,
                "duration_min": max(1, int(round(distance / speed * 60))),
                "hotspots": hotspots,
                "geometry": {
                    "type": "LineString",
                    "coordinates": [[lng, lat] for lat, lng in points],
                },
                "detail": detail,
            }
        )

    routes.sort(key=lambda item: (item["risk_score"], item["duration_min"]))
    if routes[0]["label"] != "safest":
        routes[0]["label"], routes[1]["label"] = "safest", "alternative"
    return {
        "origin": origin,
        "destination": destination,
        "transport_mode": transport_mode,
        "when": when or datetime.utcnow().isoformat() + "Z",
        "condition": (
            {
                "ksi_probability": condition["ksi_probability"],
                "risk_score": condition["risk_score"],
                "risk_band": condition["risk_band"],
                "factors": condition.get("factors", []),
                "conditions": condition.get("conditions", {}),
                "conditions_source": condition.get("conditions_source", "default"),
                "source": condition.get("source", "model"),
                "model_version": condition.get("model_version", "unknown"),
            }
            if condition
            else None
        ),
        "weights": {"hotspot": HOTSPOT_WEIGHT, "condition": CONDITION_WEIGHT},
        "routes": routes,
    }
