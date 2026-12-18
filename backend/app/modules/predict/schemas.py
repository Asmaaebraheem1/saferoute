"""Request models for the prediction endpoints (pydantic v2)."""

from __future__ import annotations

from typing import Literal

from pydantic import BaseModel, ConfigDict, Field

TransportMode = Literal["car", "motorcycle", "bicycle", "walking"]
AgeBand = Literal["16-24", "25-34", "35-44", "45-54", "55-64", "65+"]
LightConditions = Literal["daylight", "dark_lit", "dark_unlit", "dark_unknown"]
WeatherConditions = Literal["fine", "rain", "snow", "fog", "wind", "other"]
SurfaceConditions = Literal["dry", "wet", "snow", "flood", "other"]
RoadType = Literal[
    "single_carriageway", "dual_carriageway", "roundabout", "one_way", "slip_road", "unknown"
]
JunctionDetail = Literal[
    "not_at_junction", "roundabout", "t_junction", "crossroads", "private_drive", "other"
]


class PredictBody(BaseModel):
    """Exactly the features available before a crash happens."""

    model_config = ConfigDict(extra="forbid")

    cell_id: str | None = Field(default=None, examples=["51.5070:-0.1275"])
    lat: float | None = Field(default=None, ge=-90, le=90)
    lng: float | None = Field(default=None, ge=-180, le=180)
    area_id: int | None = None
    day_of_week: int = Field(default=1, ge=1, le=7)
    hour: int = Field(default=8, ge=0, le=23)
    month: int = Field(default=1, ge=1, le=12)
    transport_mode: TransportMode = "car"
    age_band: AgeBand = "25-34"
    # These three are looked up from the live forecast when the client leaves them empty.
    # Sending an explicit value still wins, so the API is backwards compatible.
    light_conditions: LightConditions | None = None
    weather_conditions: WeatherConditions | None = None
    road_surface_conditions: SurfaceConditions | None = None
    speed_limit: int | None = Field(default=None, ge=5, le=90)
    road_type: RoadType = "single_carriageway"
    junction_detail: JunctionDetail = "not_at_junction"


class BestTimeQuery(BaseModel):
    lat: float = Field(ge=-90, le=90)
    lng: float = Field(ge=-180, le=180)
    date: str | None = None
    transport_mode: TransportMode = "car"
