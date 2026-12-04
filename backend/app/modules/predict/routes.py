"""Prediction endpoints."""

from __future__ import annotations

from flask import current_app, request
from flask_jwt_extended import get_jwt_identity, jwt_required, verify_jwt_in_request
from flask_openapi3 import APIBlueprint, Tag
from pydantic import BaseModel

from app.core.errors import not_found, validation
from app.core.pagination import page_args
from app.core.rate_limit import identity_key, limiter
from app.core.responses import ok
from app.modules.predict import services
from app.modules.predict.schemas import PredictBody

bp = APIBlueprint("predict", __name__, url_prefix="/api/v1/predict")


class PredictionPath(BaseModel):
    prediction_id: int


def _locale() -> str:
    raw = request.args.get("locale") or request.headers.get("X-Locale") or "en"
    return raw.lower() if raw.lower() in {"en", "ar"} else "en"


def _optional_user() -> int | None:
    verify_jwt_in_request(optional=True)
    identity = get_jwt_identity()
    return int(identity) if identity else None


@bp.post("", tags=[Tag(name="predict")], summary="Severity estimate for one condition set")
def create_prediction(body: PredictBody):
    limiter.hit(
        identity_key("predict"),
        current_app.config["PREDICT_RATE_LIMIT_PER_HOUR"],
        3600,
    )
    result = services.predict(body.model_dump(), _optional_user(), _locale())
    return ok(result)


@bp.get("/best-time", tags=[Tag(name="predict")], summary="Safest hours for a place and date")
def best_time():
    try:
        lat = float(request.args["lat"])
        lng = float(request.args["lng"])
    except (KeyError, ValueError):
        raise validation("lat and lng are required numbers") from None
    return ok(
        services.best_time(
            lat, lng, request.args.get("date"), request.args.get("transport_mode", "car"), _locale()
        )
    )


@bp.get("/history", tags=[Tag(name="predict")], summary="My recent predictions")
@jwt_required()
def prediction_history():
    page, per_page = page_args()
    items, meta = services.history(int(get_jwt_identity()), page, per_page)
    return ok(items, meta=meta)


@bp.get("/<int:prediction_id>", tags=[Tag(name="predict")], summary="One of my predictions")
@jwt_required()
def prediction_detail(path: PredictionPath):
    from app.core.extensions import db
    from app.modules.predict.models import Prediction

    row = db.session.get(Prediction, path.prediction_id)
    if not row or row.user_id != int(get_jwt_identity()):
        raise not_found("Prediction")
    payload = row.to_api()
    payload["input"] = row.input_json
    payload["factors"] = row.top_factors_json
    return ok(payload)
