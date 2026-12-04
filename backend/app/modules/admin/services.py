"""Admin queries, audit trail and settings helpers."""

from __future__ import annotations

from datetime import datetime, timedelta, timezone

from sqlalchemy import func

from app.core.config import BASE_DIR
from app.core.db import utcnow
from app.core.extensions import db
from app.modules.admin.models import AdminAudit, ModelVersion, Setting
from app.modules.ai.models import AiUsage
from app.modules.areas.models import Area
from app.modules.auth.models import User
from app.modules.collisions.models import Collision
from app.modules.hotspots.models import Hotspot
from app.modules.predict.models import Prediction

KNOWN_SETTINGS = [
    "default_locale",
    "demo_city",
    "ai_enabled",
    "predict_rate_limit_per_hour",
    "ai_rate_limit_per_hour",
    "ai_daily_token_budget",
    "hotspots_last_built_at",
]


def audit(
    actor_id: int | None, action: str, entity: str, entity_id=None, detail: dict | None = None
) -> None:
    db.session.add(
        AdminAudit(
            actor_user_id=actor_id,
            action=action,
            entity=entity,
            entity_id=str(entity_id) if entity_id is not None else None,
            detail_json=detail or {},
        )
    )
    db.session.commit()


def dashboard() -> dict:
    day_ago = utcnow() - timedelta(days=1)
    total, ksi = db.session.query(
        func.count(Collision.id),
        func.sum(db.case((Collision.ksi.is_(True), 1), else_=0)),
    ).one()
    penalties = db.session.query(func.count(Hotspot.id)).scalar()
    predictions_24h = Prediction.query.filter(Prediction.requested_at >= day_ago).count()
    ai_calls_24h = AiUsage.query.filter(AiUsage.created_at >= day_ago).count()
    ai_tokens_24h = (
        db.session.query(
            func.coalesce(func.sum(AiUsage.prompt_tokens), 0)
            + func.coalesce(func.sum(AiUsage.completion_tokens), 0)
        )
        .filter(AiUsage.created_at >= day_ago)
        .scalar()
        or 0
    )
    bands = dict(
        db.session.query(Prediction.risk_band, func.count(Prediction.id))
        .group_by(Prediction.risk_band)
        .all()
    )
    latest_year = db.session.query(func.max(Collision.year)).scalar()
    active_model = ModelVersion.query.filter_by(is_active=True).first()
    geojson = BASE_DIR / "data" / "hotspots.geojson"
    return {
        "collisions": int(total or 0),
        "ksi_rate": round(float(ksi or 0) / total, 3) if total else 0.0,
        "hotspots": int(penalties or 0),
        "predictions_24h": predictions_24h,
        "ai_calls_24h": ai_calls_24h,
        "ai_tokens_24h": int(ai_tokens_24h),
        "bands": {band: int(bands.get(band, 0)) for band in ("safe", "caution", "danger")},
        "latest_year": int(latest_year) if latest_year else None,
        "active_model": active_model,
        "geojson": {
            "exists": geojson.exists(),
            "size_kb": round(geojson.stat().st_size / 1024, 1) if geojson.exists() else 0,
            "updated_at": (
                datetime.fromtimestamp(geojson.stat().st_mtime, tz=timezone.utc)
                if geojson.exists()
                else None
            ),
        },
        "users": User.query.count(),
        "areas": Area.query.count(),
    }


def get_settings() -> dict:
    rows = {row.key: row.value_json for row in Setting.query.all()}
    return {key: rows.get(key) for key in KNOWN_SETTINGS}


def save_settings(values: dict, actor_id: int | None) -> dict:
    saved = {}
    for key in KNOWN_SETTINGS:
        if key not in values:
            continue
        raw = values[key]
        if key in {
            "predict_rate_limit_per_hour",
            "ai_rate_limit_per_hour",
            "ai_daily_token_budget",
        }:
            value = int(raw or 0)
        elif key == "ai_enabled":
            value = str(raw).lower() in {"1", "true", "on", "yes"}
        else:
            value = str(raw)
        db.session.merge(Setting(key=key, value_json=value))
        saved[key] = value
    db.session.commit()
    audit(actor_id, "update", "settings", None, saved)
    return saved


def activate_model(version_id: int, actor_id: int | None) -> ModelVersion | None:
    target = db.session.get(ModelVersion, version_id)
    if not target:
        return None
    ModelVersion.query.filter(ModelVersion.id != version_id).update({"is_active": False})
    target.is_active = True
    db.session.commit()
    audit(actor_id, "activate_model", "model_versions", version_id, {"version": target.version})
    return target


def recent_predictions(limit: int = 50) -> list[Prediction]:
    return Prediction.query.order_by(Prediction.requested_at.desc()).limit(limit).all()


def recent_audit(limit: int = 100) -> list[AdminAudit]:
    return AdminAudit.query.order_by(AdminAudit.created_at.desc()).limit(limit).all()
