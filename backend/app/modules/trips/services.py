"""Trip persistence and the status state machine."""

from __future__ import annotations

from sqlalchemy import desc

from app.core.db import utcnow
from app.core.errors import conflict, forbidden, not_found
from app.core.extensions import db
from app.modules.trips import planner
from app.modules.trips.models import ALLOWED_TRANSITIONS, Trip, TripRoute

PLAN_CONDITION_KEYS = (
    "hour",
    "day_of_week",
    "month",
    "age_band",
    "road_type",
    "junction_detail",
    "speed_limit",
)


def plan_trip(data: dict) -> dict:
    origin = data["origin"]
    destination = data["destination"]
    conditions = {key: data.get(key) for key in PLAN_CONDITION_KEYS}
    return planner.plan(
        origin,
        destination,
        data.get("transport_mode", "car"),
        conditions=conditions,
        when=data.get("when"),
    )


def save_plan(user_id: int, data: dict, result: dict) -> dict:
    best = result["routes"][0]
    trip = Trip(
        user_id=user_id,
        status="planned",
        transport_mode=data.get("transport_mode", "car"),
        origin_area_id=(data["origin"] or {}).get("area_id"),
        dest_area_id=(data["destination"] or {}).get("area_id"),
        distance_km=best["distance_km"],
        risk_score=best["risk_score"],
        risk_band=best["risk_band"],
        hotspots_passed=len(best["hotspots"]),
    )
    db.session.add(trip)
    db.session.flush()
    for route in result["routes"]:
        db.session.add(
            TripRoute(
                trip_id=trip.id,
                label=route["label"],
                risk_score=route["risk_score"],
                risk_band=route["risk_band"],
                duration_min=route["duration_min"],
                distance_km=route["distance_km"],
                geometry_geojson=route["geometry"],
                hotspots_json=route["hotspots"],
            )
        )
    db.session.commit()
    return _with_routes(trip)


def _with_routes(trip: Trip) -> dict:
    payload = trip.to_api()
    payload["routes"] = [
        route.to_api() for route in sorted(trip.routes, key=lambda r: r.risk_score)
    ]
    return payload


def list_trips(user_id: int, status: str | None, page: int, per_page: int):
    query = Trip.query.filter_by(user_id=user_id)
    if status:
        query = query.filter_by(status=status)
    query = query.order_by(desc(Trip.created_at))
    total = query.count()
    rows = query.limit(per_page).offset((page - 1) * per_page).all()
    meta = {
        "page": page,
        "per_page": per_page,
        "total": total,
        "pages": (total + per_page - 1) // per_page,
    }
    return [_with_routes(row) for row in rows], meta


def get_trip(user_id: int, trip_id: int) -> dict:
    trip = db.session.get(Trip, trip_id)
    if not trip:
        raise not_found("Trip")
    if trip.user_id != user_id:
        raise forbidden("This trip belongs to another account")
    return _with_routes(trip)


def set_status(user_id: int, trip_id: int, new_status: str) -> dict:
    trip = get_trip(user_id, trip_id)
    current = trip["status"]
    if new_status == current:
        return trip
    if new_status not in ALLOWED_TRANSITIONS.get(current, set()):
        raise conflict(f"Cannot move a trip from {current} to {new_status}")

    row = db.session.get(Trip, trip_id)
    row.status = new_status
    if new_status == "active" and row.started_at is None:
        row.started_at = utcnow()
    if new_status in {"completed", "cancelled"}:
        row.ended_at = utcnow()
    db.session.commit()
    return _with_routes(row)


def summary(user_id: int, trip_id: int) -> dict:
    trip = get_trip(user_id, trip_id)
    best = trip["routes"][0] if trip["routes"] else {}
    return {
        "trip_id": trip["id"],
        "status": trip["status"],
        "started_at": trip["started_at"],
        "ended_at": trip["ended_at"],
        "distance_km": trip["distance_km"],
        "risk_score": trip["risk_score"],
        "risk_band": trip["risk_band"],
        "hotspots_passed": trip["hotspots_passed"],
        "alerts_count": trip["alerts_count"],
        "best_route": best.get("label"),
        "saved_minutes": (
            round((trip["routes"][-1]["duration_min"] or 0) - (best.get("duration_min") or 0), 1)
            if best
            else 0
        ),
        "headline_en": _headline(trip, "en"),
        "headline_ar": _headline(trip, "ar"),
    }


def _headline(trip: dict, locale: str) -> str:
    band = trip.get("risk_band") or "safe"
    texts = {
        "en": {
            "safe": "You kept to the safer corridors for most of the drive.",
            "caution": "The route crossed busier hotspots - slow down at the marked cells.",
            "danger": (
                "This route passes several high-severity cells. "
                "Consider the safest option next time."
            ),
        },
        "ar": {
            "safe": "التزمت بالممرات الأكثر أماناً في معظم الرحلة.",
            "caution": "مرّ المسار بنقاط أكثر خطورة - خفّف السرعة عند الخلايا المحددة.",
            "danger": (
                "يمر هذا المسار بعدة خلايا عالية الخطورة. "
                "جرّب المسار الأكثر أماناً في المرة القادمة."
            ),
        },
    }
    return texts[locale][band]
