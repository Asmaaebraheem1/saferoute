"""Saved places CRUD (owner scoped)."""

from __future__ import annotations

from sqlalchemy import desc

from app.core.errors import conflict, forbidden, not_found, validation
from app.core.extensions import db
from app.modules.areas.models import Area
from app.modules.saved.models import SavedPlace


def _nearest_area(lat: float, lng: float) -> Area | None:
    areas = Area.query.filter_by(is_active=True).all()
    if not areas:
        return None
    return min(areas, key=lambda area: (area.lat - lat) ** 2 + (area.lng - lng) ** 2)


def _place_payload(row: SavedPlace) -> dict:
    payload = row.to_api()
    if payload.get("area_id") is None:
        area = _nearest_area(row.lat, row.lng)
        if area:
            payload["area_id"] = area.id
    return payload


def list_places(user_id: int) -> list[dict]:
    rows = SavedPlace.query.filter_by(user_id=user_id).order_by(desc(SavedPlace.created_at)).all()
    return [_place_payload(row) for row in rows]


def create(user_id: int, data: dict) -> dict:
    label = data["label"].strip()
    if SavedPlace.query.filter_by(user_id=user_id, label=label).first():
        raise conflict("You already saved a place with this label")
    area_id = data.get("area_id")
    if area_id is not None:
        if not db.session.get(Area, area_id):
            raise validation("area_id does not exist")
    else:
        area = _nearest_area(data["lat"], data["lng"])
        area_id = area.id if area else None
    row = SavedPlace(
        user_id=user_id,
        label=label,
        lat=data["lat"],
        lng=data["lng"],
        area_id=area_id,
    )
    db.session.add(row)
    db.session.commit()
    return _place_payload(row)


def delete(user_id: int, place_id: int) -> None:
    row = db.session.get(SavedPlace, place_id)
    if not row:
        raise not_found("Saved place")
    if row.user_id != user_id:
        raise forbidden("This place belongs to another account")
    db.session.delete(row)
    db.session.commit()
