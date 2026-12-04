"""collisions, vehicles, casualties tables."""

from __future__ import annotations

from app.core.db import utcnow
from app.core.extensions import db

SEVERITIES = ("slight", "serious", "fatal")


class Collision(db.Model):
    __tablename__ = "collisions"

    id = db.Column(db.Integer, primary_key=True)
    source_ref = db.Column(db.Text, nullable=False, unique=True)
    occurred_at = db.Column(db.DateTime, nullable=False, index=True)
    year = db.Column(db.Integer, nullable=False, index=True)
    month = db.Column(db.Integer, nullable=False)
    day_of_week = db.Column(db.Integer, nullable=False)
    hour = db.Column(db.Integer, nullable=False)
    longitude = db.Column(db.Float, nullable=False)
    latitude = db.Column(db.Float, nullable=False)
    severity = db.Column(db.Text, nullable=False, index=True)
    ksi = db.Column(db.Boolean, nullable=False, index=True)
    speed_limit = db.Column(db.Integer, nullable=True)
    road_type = db.Column(db.Text, nullable=True)
    junction_detail = db.Column(db.Text, nullable=True)
    light_conditions = db.Column(db.Text, nullable=True)
    weather_conditions = db.Column(db.Text, nullable=True)
    road_surface_conditions = db.Column(db.Text, nullable=True)
    urban_or_rural = db.Column(db.Text, nullable=True)
    number_of_vehicles = db.Column(db.Integer, nullable=False, default=1)
    number_of_casualties = db.Column(db.Integer, nullable=False, default=0)
    area_id = db.Column(db.Integer, db.ForeignKey("areas.id", ondelete="SET NULL"), nullable=True)
    cell_id = db.Column(db.Text, nullable=False, index=True)
    created_at = db.Column(db.DateTime, nullable=False, default=utcnow)

    area = db.relationship("Area", back_populates="collisions")
    vehicles = db.relationship("Vehicle", back_populates="collision", cascade="all, delete-orphan")
    casualties = db.relationship(
        "Casualty", back_populates="collision", cascade="all, delete-orphan"
    )

    __table_args__ = (db.Index("ix_collisions_area", "area_id"),)

    def to_api(self) -> dict:
        return {
            "id": self.id,
            "occurred_at": self.occurred_at.isoformat() if self.occurred_at else None,
            "latitude": self.latitude,
            "longitude": self.longitude,
            "severity": self.severity,
            "ksi": self.ksi,
            "speed_limit": self.speed_limit,
            "road_type": self.road_type,
            "light_conditions": self.light_conditions,
            "weather_conditions": self.weather_conditions,
            "area_id": self.area_id,
            "number_of_vehicles": self.number_of_vehicles,
            "number_of_casualties": self.number_of_casualties,
        }


class Vehicle(db.Model):
    __tablename__ = "vehicles"

    id = db.Column(db.Integer, primary_key=True)
    collision_id = db.Column(
        db.Integer, db.ForeignKey("collisions.id", ondelete="CASCADE"), nullable=False, index=True
    )
    vehicle_type = db.Column(db.Text, nullable=False)
    driver_age_band = db.Column(db.Text, nullable=True)
    driver_sex = db.Column(db.Text, nullable=True)
    manoeuvre = db.Column(db.Text, nullable=True)
    created_at = db.Column(db.DateTime, nullable=False, default=utcnow)

    collision = db.relationship("Collision", back_populates="vehicles")


class Casualty(db.Model):
    __tablename__ = "casualties"

    id = db.Column(db.Integer, primary_key=True)
    collision_id = db.Column(
        db.Integer, db.ForeignKey("collisions.id", ondelete="CASCADE"), nullable=False, index=True
    )
    casualty_class = db.Column(db.Text, nullable=False)
    casualty_type = db.Column(db.Text, nullable=True)
    age_band = db.Column(db.Text, nullable=True)
    sex = db.Column(db.Text, nullable=True)
    injury_severity = db.Column(db.Text, nullable=False)
    created_at = db.Column(db.DateTime, nullable=False, default=utcnow)

    collision = db.relationship("Collision", back_populates="casualties")
