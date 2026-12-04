"""reports table."""

from __future__ import annotations

from app.core.db import utcnow
from app.core.extensions import db


class Report(db.Model):
    __tablename__ = "reports"

    id = db.Column(db.Integer, primary_key=True)
    scope = db.Column(db.Text, nullable=False, default="weekly")
    user_id = db.Column(db.Integer, db.ForeignKey("users.id", ondelete="CASCADE"), nullable=True)
    area_id = db.Column(db.Integer, db.ForeignKey("areas.id", ondelete="CASCADE"), nullable=True)
    period_start = db.Column(db.Date, nullable=False)
    period_end = db.Column(db.Date, nullable=False)
    payload_json = db.Column(db.JSON, nullable=False, default=dict)
    created_at = db.Column(db.DateTime, nullable=False, default=utcnow)

    area = db.relationship("Area")

    __table_args__ = (db.Index("ix_reports_scope_period", "scope", "period_start"),)

    def to_api(self, locale: str = "en") -> dict:
        return {
            "id": self.id,
            "scope": self.scope,
            "area_id": self.area_id,
            "area_name": (
                (self.area.name_ar if locale == "ar" else self.area.name_en) if self.area else None
            ),
            "period_start": self.period_start.isoformat(),
            "period_end": self.period_end.isoformat(),
            "payload": self.payload_json,
        }
