"""Trip request models."""

from __future__ import annotations

from typing import Literal

from pydantic import BaseModel, ConfigDict, Field


class Point(BaseModel):
    model_config = ConfigDict(extra="forbid")

    lat: float = Field(ge=-90, le=90)
    lng: float = Field(ge=-180, le=180)
    area_id: int | None = None
    label: str | None = None


class PlanBody(BaseModel):
    model_config = ConfigDict(extra="forbid")

    origin: Point
    destination: Point
    when: str | None = None
    transport_mode: Literal["car", "motorcycle", "bicycle", "walking"] = "car"
    # Conditions that let the planner score the trip with the served ML artifact.
    hour: int | None = Field(default=None, ge=0, le=23)
    day_of_week: int | None = Field(default=None, ge=1, le=7)
    month: int | None = Field(default=None, ge=1, le=12)
    age_band: str | None = None
    road_type: str | None = None
    junction_detail: str | None = None
    speed_limit: int | None = Field(default=None, ge=10, le=130)


class StartBody(BaseModel):
    model_config = ConfigDict(extra="forbid")

    plan_id: int | None = None
    origin_area_id: int | None = None
    dest_area_id: int | None = None
    transport_mode: Literal["car", "motorcycle", "bicycle", "walking"] = "car"


class UpdateBody(BaseModel):
    model_config = ConfigDict(extra="forbid")

    status: Literal["active", "completed", "cancelled"]
