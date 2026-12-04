"""AI request models."""

from __future__ import annotations

from typing import Literal

from pydantic import BaseModel, ConfigDict


class ExplainBody(BaseModel):
    model_config = ConfigDict(extra="forbid")

    prediction_id: int | None = None
    payload: dict | None = None
    locale: Literal["en", "ar"] = "en"
