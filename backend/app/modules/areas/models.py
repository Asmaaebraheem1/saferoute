"""areas table."""

from __future__ import annotations

from app.core.db import TimestampsMixin
from app.core.extensions import db


class Area(TimestampsMixin, db.Model):
    __tablename__ = "areas"

    id = db.Column(db.Integer, primary_key=True)
    code = db.Column(db.Text, nullable=False, unique=True)
    name_en = db.Column(db.Text, nullable=False, index=True)
    name_ar = db.Column(db.Text, nullable=False)
    region_en = db.Column(db.Text, nullable=False)
    region_ar = db.Column(db.Text, nullable=False)
    lat = db.Column(db.Float, nullable=False)
    lng = db.Column(db.Float, nullable=False)
    population_band = db.Column(db.Text, nullable=True)
    is_active = db.Column(db.Boolean, nullable=False, default=True)

    collisions = db.relationship("Collision", back_populates="area")

    def to_api(self, locale: str = "en") -> dict:
        return {
            "id": self.id,
            "code": self.code,
            "name": self.name_ar if locale == "ar" else self.name_en,
            "name_en": self.name_en,
            "name_ar": self.name_ar,
            "region": self.region_ar if locale == "ar" else self.region_en,
            "lat": self.lat,
            "lng": self.lng,
            "population_band": self.population_band,
            "is_active": self.is_active,
        }
