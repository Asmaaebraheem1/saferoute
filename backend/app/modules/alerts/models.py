"""alerts table."""

from __future__ import annotations

from app.core.db import utcnow
from app.core.extensions import db

ALERT_KINDS = ("weather", "hotspot", "trip", "system")


class Alert(db.Model):
    __tablename__ = "alerts"

    id = db.Column(db.Integer, primary_key=True)
    user_id = db.Column(
        db.Integer, db.ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True
    )
    kind = db.Column(db.Text, nullable=False, default="system")
    title_en = db.Column(db.Text, nullable=False)
    title_ar = db.Column(db.Text, nullable=False)
    body_en = db.Column(db.Text, nullable=False)
    body_ar = db.Column(db.Text, nullable=False)
    is_read = db.Column(db.Boolean, nullable=False, default=False, index=True)
    collision_id = db.Column(
        db.Integer, db.ForeignKey("collisions.id", ondelete="SET NULL"), nullable=True
    )
    cell_id = db.Column(db.Text, nullable=True)
    created_at = db.Column(db.DateTime, nullable=False, default=utcnow, index=True)

    def to_api(self, locale: str = "en") -> dict:
        return {
            "id": self.id,
            "kind": self.kind,
            "title": self.title_ar if locale == "ar" else self.title_en,
            "body": self.body_ar if locale == "ar" else self.body_en,
            "is_read": self.is_read,
            "cell_id": self.cell_id,
            "created_at": self.created_at.isoformat() if self.created_at else None,
        }
