"""saved_places table."""

from __future__ import annotations

from app.core.db import utcnow
from app.core.extensions import db


class SavedPlace(db.Model):
    __tablename__ = "saved_places"

    id = db.Column(db.Integer, primary_key=True)
    user_id = db.Column(
        db.Integer, db.ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True
    )
    label = db.Column(db.Text, nullable=False)
    area_id = db.Column(db.Integer, db.ForeignKey("areas.id", ondelete="SET NULL"), nullable=True)
    lat = db.Column(db.Float, nullable=False)
    lng = db.Column(db.Float, nullable=False)
    created_at = db.Column(db.DateTime, nullable=False, default=utcnow)

    area = db.relationship("Area")

    __table_args__ = (db.UniqueConstraint("user_id", "label", name="ux_saved_places_user_label"),)

    def to_api(self) -> dict:
        return {
            "id": self.id,
            "label": self.label,
            "area_id": self.area_id,
            "lat": self.lat,
            "lng": self.lng,
            "created_at": self.created_at.isoformat() if self.created_at else None,
        }
