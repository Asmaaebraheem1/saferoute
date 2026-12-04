"""predictions table."""

from __future__ import annotations

from app.core.db import utcnow
from app.core.extensions import db


class Prediction(db.Model):
    __tablename__ = "predictions"

    id = db.Column(db.Integer, primary_key=True)
    user_id = db.Column(db.Integer, db.ForeignKey("users.id", ondelete="SET NULL"), nullable=True)
    area_id = db.Column(db.Integer, db.ForeignKey("areas.id", ondelete="SET NULL"), nullable=True)
    requested_at = db.Column(db.DateTime, nullable=False, default=utcnow, index=True)
    input_json = db.Column(db.JSON, nullable=False)
    ksi_probability = db.Column(db.Float, nullable=False)
    risk_score = db.Column(db.Float, nullable=False)
    risk_band = db.Column(db.Text, nullable=False)
    top_factors_json = db.Column(db.JSON, nullable=False, default=list)
    model_version = db.Column(db.Text, nullable=False)
    source = db.Column(db.Text, nullable=False, default="model")

    __table_args__ = (db.Index("ix_predictions_user", "user_id"),)

    def to_api(self) -> dict:
        return {
            "id": self.id,
            "area_id": self.area_id,
            "requested_at": self.requested_at.isoformat() if self.requested_at else None,
            "ksi_probability": round(self.ksi_probability, 4),
            "risk_score": round(self.risk_score, 1),
            "risk_band": self.risk_band,
            "model_version": self.model_version,
            "source": self.source,
        }
