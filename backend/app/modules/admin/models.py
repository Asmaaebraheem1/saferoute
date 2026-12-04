"""model_versions, admin_audit, settings."""

from __future__ import annotations

from app.core.db import utcnow
from app.core.extensions import db


class ModelVersion(db.Model):
    __tablename__ = "model_versions"

    id = db.Column(db.Integer, primary_key=True)
    version = db.Column(db.Text, nullable=False, unique=True)
    trained_at = db.Column(db.DateTime, nullable=False, default=utcnow)
    years_json = db.Column(db.JSON, nullable=False, default=dict)
    threshold = db.Column(db.Float, nullable=False, default=0.5)
    metrics_json = db.Column(db.JSON, nullable=False, default=dict)
    features_json = db.Column(db.JSON, nullable=False, default=list)
    artifact_path = db.Column(db.Text, nullable=False)
    checksum = db.Column(db.Text, nullable=False)
    is_active = db.Column(db.Boolean, nullable=False, default=False, index=True)
    notes = db.Column(db.Text, nullable=True)
    created_at = db.Column(db.DateTime, nullable=False, default=utcnow)

    def to_api(self) -> dict:
        return {
            "id": self.id,
            "version": self.version,
            "trained_at": self.trained_at.isoformat() if self.trained_at else None,
            "threshold": self.threshold,
            "metrics": self.metrics_json,
            "features": self.features_json,
            "artifact_path": self.artifact_path,
            "checksum": self.checksum,
            "is_active": self.is_active,
            "notes": self.notes,
        }


class AdminAudit(db.Model):
    __tablename__ = "admin_audit"

    id = db.Column(db.Integer, primary_key=True)
    actor_user_id = db.Column(
        db.Integer, db.ForeignKey("users.id", ondelete="SET NULL"), nullable=True
    )
    action = db.Column(db.Text, nullable=False)
    entity = db.Column(db.Text, nullable=False)
    entity_id = db.Column(db.Text, nullable=True)
    detail_json = db.Column(db.JSON, nullable=True)
    created_at = db.Column(db.DateTime, nullable=False, default=utcnow, index=True)


class Setting(db.Model):
    __tablename__ = "settings"

    key = db.Column(db.Text, primary_key=True)
    value_json = db.Column(db.JSON, nullable=False)
    updated_at = db.Column(db.DateTime, nullable=False, default=utcnow, onupdate=utcnow)
