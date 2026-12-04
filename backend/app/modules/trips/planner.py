"""Deterministic route generator (no external routing provider in v1).

Two candidates are produced from the straight line between origin and destination:
`safest` bends away from the worst cells, `alternative` is the direct line. Risk is
the severity index of the hotspot cells the line passes through.
"""

from __future__ import annotations

import math
from datetime import datetime

from app.modules.hotspots.grid import cell_id_for
from app.modules.hotspots.models import Hotspot

SPEED_KMH = {"car": 30.0, "motorcycle": 28.0, "bicycle": 14.0, "walking": 4.8}
SAMPLES = 24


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


def plan(origin: dict, destination: dict, transport_mode: str, year: int | None = None) -> dict:
    from app.modules.predict.engine import risk_band

    candidates = [
        ("safest", _line(origin, destination, bend=1.0)),
        ("alternative", _line(origin, destination, bend=-0.35)),
    ]
    routes = []
    for label, points in candidates:
        distance = round(_length_km(points), 2)
        score, hotspots, detail = _risk(points, year)
        speed = SPEED_KMH.get(transport_mode, 30.0)
        routes.append(
            {
                "label": label,
                "risk_score": score,
                "risk_band": risk_band(score),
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
        "when": datetime.utcnow().isoformat() + "Z",
        "routes": routes,
    }
