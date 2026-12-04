"""Auth request models."""

from __future__ import annotations

from typing import Literal

from pydantic import BaseModel, ConfigDict, EmailStr, Field


class RegisterBody(BaseModel):
    model_config = ConfigDict(extra="forbid")

    email: EmailStr
    password: str = Field(min_length=8, max_length=128)
    display_name: str = Field(min_length=2, max_length=60)
    locale: Literal["en", "ar"] = "ar"
    transport_mode: Literal["car", "motorcycle", "bicycle", "walking"] = "car"
    age_band: Literal["16-24", "25-34", "35-44", "45-54", "55-64", "65+"] = "25-34"


class LoginBody(BaseModel):
    model_config = ConfigDict(extra="forbid")

    email: EmailStr
    password: str = Field(min_length=1, max_length=128)


class RefreshBody(BaseModel):
    model_config = ConfigDict(extra="forbid")

    refresh_token: str | None = None


class UpdateMeBody(BaseModel):
    model_config = ConfigDict(extra="forbid")

    display_name: str | None = Field(default=None, min_length=2, max_length=60)
    locale: Literal["en", "ar"] | None = None
    transport_mode: Literal["car", "motorcycle", "bicycle", "walking"] | None = None
    age_band: Literal["16-24", "25-34", "35-44", "45-54", "55-64", "65+"] | None = None
    home_area_id: int | None = None


class ForgotBody(BaseModel):
    model_config = ConfigDict(extra="forbid")

    email: EmailStr
