"""Saved place endpoints."""

from __future__ import annotations

from flask_jwt_extended import get_jwt_identity, jwt_required
from flask_openapi3 import APIBlueprint, Tag
from pydantic import BaseModel

from app.core.responses import created, no_content, ok
from app.modules.saved import services
from app.modules.saved.schemas import SavedPlaceBody

bp = APIBlueprint("saved", __name__, url_prefix="/api/v1/saved-places")


class PlacePath(BaseModel):
    place_id: int


@bp.get("", tags=[Tag(name="saved")], summary="My saved places")
@jwt_required()
def list_saved():
    return ok(services.list_places(int(get_jwt_identity())))


@bp.post("", tags=[Tag(name="saved")], summary="Save a place")
@jwt_required()
def create_saved(body: SavedPlaceBody):
    return created(services.create(int(get_jwt_identity()), body.model_dump()))


@bp.delete("/<int:place_id>", tags=[Tag(name="saved")], summary="Delete a saved place")
@jwt_required()
def delete_saved(path: PlacePath):
    services.delete(int(get_jwt_identity()), path.place_id)
    return no_content()
