"""Saved place models."""

from __future__ import annotations

from pydantic import BaseModel, ConfigDict, Field


class SavedPlaceBody(BaseModel):
    model_config = ConfigDict(extra="forbid")

    label: str = Field(min_length=1, max_length=80)
    lat: float = Field(ge=-90, le=90)
    lng: float = Field(ge=-180, le=180)
    area_id: int | None = None
