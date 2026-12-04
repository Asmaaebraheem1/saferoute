"""hotspots table (one row per cell per year)."""

from __future__ import annotations

from app.core.db import utcnow
from app.core.extensions import db


class Hotspot(db.Model):
    __tablename__ = "hotspots"

    id = db.Column(db.Integer, primary_key=True)
    cell_id = db.Column(db.Text, nullable=False)
    period_year = db.Column(db.Integer, nullable=False)
    area_id = db.Column(db.Integer, db.ForeignKey("areas.id", ondelete="SET NULL"), nullable=True)
    center_lat = db.Column(db.Float, nullable=False)
    center_lng = db.Column(db.Float, nullable=False)
    boundary_geojson = db.Column(db.Text, nullable=True)
    collision_count = db.Column(db.Integer, nullable=False, default=0)
    ksi_count = db.Column(db.Integer, nullable=False, default=0)
    risk_index = db.Column(db.Float, nullable=False, index=True)
    rank = db.Column(db.Integer, nullable=True)
    top_hour = db.Column(db.Integer, nullable=True)
    top_day = db.Column(db.Integer, nullable=True)
    top_condition_en = db.Column(db.Text, nullable=True)
    top_condition_ar = db.Column(db.Text, nullable=True)
    trend_delta = db.Column(db.Float, nullable=True)
    updated_at = db.Column(db.DateTime, nullable=False, default=utcnow, onupdate=utcnow)

    __table_args__ = (
        db.UniqueConstraint("cell_id", "period_year", name="ux_hotspots_cell_period"),
    )

    def risk_band(self) -> str:
        if self.risk_index >= 65:
            return "danger"
        if self.risk_index >= 35:
            return "caution"
        return "safe"

    def to_geojson_feature(self, locale: str = "en") -> dict:
        return {
            "type": "Feature",
            "id": f"{self.cell_id}-{self.period_year}",
            "geometry": {
                "type": "Point",
                "coordinates": [self.center_lng, self.center_lat],
            },
            "properties": {
                "cell_id": self.cell_id,
                "year": self.period_year,
                "area_id": self.area_id,
                "collision_count": self.collision_count,
                "ksi_count": self.ksi_count,
                "risk_index": round(self.risk_index, 1),
                "risk_band": self.risk_band(),
                "rank": self.rank,
                "top_hour": self.top_hour,
                "top_day": self.top_day,
                "top_condition": self.top_condition_ar if locale == "ar" else self.top_condition_en,
                "trend_delta": self.trend_delta,
            },
        }

    def to_api(self, locale: str = "en") -> dict:
        props = self.to_geojson_feature(locale)["properties"]
        props.update({"center_lat": self.center_lat, "center_lng": self.center_lng})
        return props
