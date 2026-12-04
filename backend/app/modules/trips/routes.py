"""Trip endpoints."""

from __future__ import annotations

from flask import request
from flask_jwt_extended import get_jwt_identity, jwt_required, verify_jwt_in_request
from flask_openapi3 import APIBlueprint, Tag
from pydantic import BaseModel

from app.core.pagination import page_args
from app.core.responses import created, ok
from app.modules.trips import services
from app.modules.trips.schemas import PlanBody, StartBody, UpdateBody

bp = APIBlueprint("trips", __name__, url_prefix="/api/v1/trips")


class TripPath(BaseModel):
    trip_id: int


@bp.post("/plan", tags=[Tag(name="trips")], summary="Two candidate routes with risk scores")
def plan(body: PlanBody):
    verify_jwt_in_request(optional=True)
    identity = get_jwt_identity()
    data = body.model_dump()
    result = services.plan_trip(data)
    if identity:
        result = {**result, "trip": services.save_plan(int(identity), data, result)}
    return ok(result)


@bp.post("", tags=[Tag(name="trips")], summary="Start a trip")
@jwt_required()
def start(body: StartBody):
    data = {
        "origin": {"lat": 51.507, "lng": -0.128, "area_id": body.origin_area_id},
        "destination": {"lat": 51.519, "lng": -0.102, "area_id": body.dest_area_id},
        "transport_mode": body.transport_mode,
    }
    from app.core.errors import validation
    from app.core.extensions import db
    from app.modules.areas.models import Area

    for area_id in (body.origin_area_id, body.dest_area_id):
        if area_id is not None and not db.session.get(Area, area_id):
            raise validation(f"area {area_id} does not exist")
    for key in ("origin", "destination"):
        area_id = data[key]["area_id"]
        if area_id:
            area = db.session.get(Area, area_id)
            data[key]["lat"], data[key]["lng"] = area.lat, area.lng

    result = services.plan_trip(data)
    return created(services.save_plan(int(get_jwt_identity()), data, result))


@bp.get("", tags=[Tag(name="trips")], summary="My trips")
@jwt_required()
def list_trips():
    page, per_page = page_args()
    items, meta = services.list_trips(
        int(get_jwt_identity()), request.args.get("status"), page, per_page
    )
    return ok(items, meta=meta)


@bp.get("/<int:trip_id>", tags=[Tag(name="trips")], summary="Trip + routes")
@jwt_required()
def trip_detail(path: TripPath):
    return ok(services.get_trip(int(get_jwt_identity()), path.trip_id))


@bp.get("/<int:trip_id>/summary", tags=[Tag(name="trips")], summary="Summary card")
@jwt_required()
def trip_summary(path: TripPath):
    return ok(services.summary(int(get_jwt_identity()), path.trip_id))


@bp.patch("/<int:trip_id>", tags=[Tag(name="trips")], summary="Complete or cancel")
@jwt_required()
def update_trip(path: TripPath, body: UpdateBody):
    return ok(services.set_status(int(get_jwt_identity()), path.trip_id, body.status))
