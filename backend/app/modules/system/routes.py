"""Public system endpoints: health and meta contract."""

from __future__ import annotations

from flask import current_app
from flask_openapi3 import APIBlueprint, Tag

from app.core.config import APP_VERSION
from app.core.extensions import db
from app.core.rate_limit import limiter  # noqa: F401  (imported for app wiring symmetry)
from app.core.responses import ok
from app.modules.predict.engine import MODEL  # lazy-safe: engine exposes a status object

bp = APIBlueprint("system", __name__, url_prefix="/api/v1")

ENUMS = {
    "transport_modes": ["car", "motorcycle", "bicycle", "walking"],
    "age_bands": ["16-24", "25-34", "35-44", "45-54", "55-64", "65+"],
    "severities": ["slight", "serious", "fatal"],
    "risk_bands": ["safe", "caution", "danger"],
    "light_conditions": ["daylight", "dark_lit", "dark_unlit"],
    "weather_conditions": ["fine", "rain", "snow", "fog", "wind", "other"],
    "road_surface_conditions": ["dry", "wet", "snow", "flood", "other"],
    "road_types": ["single_carriageway", "dual_carriageway", "roundabout", "one_way"],
    "junction_details": ["not_at_junction", "roundabout", "t_junction", "crossroads", "other"],
}


@bp.get("/health", tags=[Tag(name="system")], summary="Liveness + model status")
def health():
    db_status = "ok"
    try:
        db.session.execute(db.text("SELECT 1"))
    except Exception:  # pragma: no cover - only on a broken DB
        db_status = "error"
    return ok(
        {
            "status": "ok",
            "db": db_status,
            "model": MODEL.status(),
            "version": APP_VERSION,
        }
    )


@bp.get("/meta", tags=[Tag(name="system")], summary="Enums and limits used by the app")
def meta():
    return ok(
        {
            "app": {
                "name": "SafeRoute",
                "version": APP_VERSION,
                "languages": ["en", "ar"],
                "demo_city": current_app.config.get("DEMO_CITY", "London"),
            },
            "enums": ENUMS,
            "bands": {"caution": 35, "danger": 65},
            "limits": {
                "predict_per_hour": current_app.config["PREDICT_RATE_LIMIT_PER_HOUR"],
                "ai_per_hour": current_app.config["AI_RATE_LIMIT_PER_HOUR"],
                "per_page_max": 50,
            },
        }
    )
