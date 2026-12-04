"""trips and trip_routes tables."""

from __future__ import annotations

from app.core.db import TimestampsMixin, utcnow
from app.core.extensions import db

TRIP_STATUSES = ("planned", "active", "completed", "cancelled")
ALLOWED_TRANSITIONS = {
    "planned": {"active", "cancelled"},
    "active": {"completed", "cancelled"},
    "completed": set(),
    "cancelled": set(),
}


class Trip(TimestampsMixin, db.Model):
    __tablename__ = "trips"

    id = db.Column(db.Integer, primary_key=True)
    user_id = db.Column(
        db.Integer, db.ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True
    )
    status = db.Column(db.Text, nullable=False, default="planned", index=True)
    transport_mode = db.Column(db.Text, nullable=False, default="car")
    started_at = db.Column(db.DateTime, nullable=True, index=True)
    ended_at = db.Column(db.DateTime, nullable=True)
    origin_area_id = db.Column(
        db.Integer, db.ForeignKey("areas.id", ondelete="SET NULL"), nullable=True
    )
    dest_area_id = db.Column(
        db.Integer, db.ForeignKey("areas.id", ondelete="SET NULL"), nullable=True
    )
    distance_km = db.Column(db.Float, nullable=True)
    risk_score = db.Column(db.Float, nullable=True)
    risk_band = db.Column(db.Text, nullable=True)
    alerts_count = db.Column(db.Integer, nullable=False, default=0)
    hotspots_passed = db.Column(db.Integer, nullable=False, default=0)
    planned_for = db.Column(db.DateTime, nullable=True)

    routes = db.relationship("TripRoute", back_populates="trip", cascade="all, delete-orphan")
    origin_area = db.relationship("Area", foreign_keys=[origin_area_id])
    dest_area = db.relationship("Area", foreign_keys=[dest_area_id])

    def to_api(self) -> dict:
        return {
            "id": self.id,
            "status": self.status,
            "transport_mode": self.transport_mode,
            "started_at": self.started_at.isoformat() if self.started_at else None,
            "ended_at": self.ended_at.isoformat() if self.ended_at else None,
            "planned_for": self.planned_for.isoformat() if self.planned_for else None,
            "origin_area_id": self.origin_area_id,
            "dest_area_id": self.dest_area_id,
            "distance_km": self.distance_km,
            "risk_score": self.risk_score,
            "risk_band": self.risk_band,
            "alerts_count": self.alerts_count,
            "hotspots_passed": self.hotspots_passed,
            "created_at": self.created_at.isoformat() if self.created_at else None,
        }


class TripRoute(db.Model):
    __tablename__ = "trip_routes"

    id = db.Column(db.Integer, primary_key=True)
    trip_id = db.Column(
        db.Integer, db.ForeignKey("trips.id", ondelete="CASCADE"), nullable=False, index=True
    )
    label = db.Column(db.Text, nullable=False, default="safest")
    risk_score = db.Column(db.Float, nullable=False, default=0)
    risk_band = db.Column(db.Text, nullable=False, default="safe")
    duration_min = db.Column(db.Integer, nullable=True)
    distance_km = db.Column(db.Float, nullable=True)
    geometry_geojson = db.Column(db.JSON, nullable=True)
    hotspots_json = db.Column(db.JSON, nullable=True)
    created_at = db.Column(db.DateTime, nullable=False, default=utcnow)

    trip = db.relationship("Trip", back_populates="routes")

    def to_api(self) -> dict:
        return {
            "id": self.id,
            "label": self.label,
            "risk_score": self.risk_score,
            "risk_band": self.risk_band,
            "duration_min": self.duration_min,
            "distance_km": self.distance_km,
            "geometry": self.geometry_geojson,
            "hotspots": self.hotspots_json or [],
        }
