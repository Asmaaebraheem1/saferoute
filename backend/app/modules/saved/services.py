"""Saved places CRUD (owner scoped)."""

from __future__ import annotations

from sqlalchemy import desc

from app.core.errors import conflict, forbidden, not_found
from app.core.extensions import db
from app.modules.saved.models import SavedPlace


def list_places(user_id: int) -> list[dict]:
    rows = SavedPlace.query.filter_by(user_id=user_id).order_by(desc(SavedPlace.created_at)).all()
    return [row.to_api() for row in rows]


def create(user_id: int, data: dict) -> dict:
    label = data["label"].strip()
    if SavedPlace.query.filter_by(user_id=user_id, label=label).first():
        raise conflict("You already saved a place with this label")
    row = SavedPlace(
        user_id=user_id,
        label=label,
        lat=data["lat"],
        lng=data["lng"],
        area_id=data.get("area_id"),
    )
    db.session.add(row)
    db.session.commit()
    return row.to_api()


def delete(user_id: int, place_id: int) -> None:
    row = db.session.get(SavedPlace, place_id)
    if not row:
        raise not_found("Saved place")
    if row.user_id != user_id:
        raise forbidden("This place belongs to another account")
    db.session.delete(row)
    db.session.commit()
