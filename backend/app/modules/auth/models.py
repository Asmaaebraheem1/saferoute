"""users, refresh_tokens, driver_profiles (docs/05-data-model.md)."""

from __future__ import annotations

from app.core.db import TimestampsMixin, utcnow
from app.core.extensions import db

ROLES = ("driver", "admin")
LOCALES = ("en", "ar")


class User(TimestampsMixin, db.Model):
    __tablename__ = "users"

    id = db.Column(db.Integer, primary_key=True)
    email = db.Column(db.Text, nullable=False, unique=True, index=True)
    password_hash = db.Column(db.Text, nullable=False)
    display_name = db.Column(db.Text, nullable=False)
    role = db.Column(db.Text, nullable=False, default="driver")
    locale = db.Column(db.Text, nullable=False, default="ar")
    is_active = db.Column(db.Boolean, nullable=False, default=True)
    last_login_at = db.Column(db.DateTime, nullable=True)

    profile = db.relationship(
        "DriverProfile", back_populates="user", uselist=False, cascade="all, delete-orphan"
    )
    tokens = db.relationship("RefreshToken", back_populates="user", cascade="all, delete-orphan")

    def to_api(self) -> dict:
        return {
            "id": self.id,
            "email": self.email,
            "display_name": self.display_name,
            "role": self.role,
            "locale": self.locale,
            "is_active": self.is_active,
            "created_at": self.created_at.isoformat() if self.created_at else None,
        }

    def __repr__(self) -> str:  # pragma: no cover - debug helper
        return f"<User {self.id} {self.email}>"


class RefreshToken(db.Model):
    __tablename__ = "refresh_tokens"

    id = db.Column(db.Integer, primary_key=True)
    user_id = db.Column(db.Integer, db.ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    token_hash = db.Column(db.Text, nullable=False, unique=True)
    expires_at = db.Column(db.DateTime, nullable=False)
    revoked_at = db.Column(db.DateTime, nullable=True)
    created_at = db.Column(db.DateTime, nullable=False, default=utcnow)

    user = db.relationship("User", back_populates="tokens")

    __table_args__ = (db.Index("ix_refresh_tokens_user", "user_id"),)

    def is_usable(self) -> bool:
        return self.revoked_at is None and self.expires_at > utcnow()


class DriverProfile(TimestampsMixin, db.Model):
    __tablename__ = "driver_profiles"

    id = db.Column(db.Integer, primary_key=True)
    user_id = db.Column(
        db.Integer, db.ForeignKey("users.id", ondelete="CASCADE"), nullable=False, unique=True
    )
    transport_mode = db.Column(db.Text, nullable=False, default="car")
    age_band = db.Column(db.Text, nullable=False, default="25-34")
    home_area_id = db.Column(
        db.Integer, db.ForeignKey("areas.id", ondelete="SET NULL"), nullable=True
    )

    user = db.relationship("User", back_populates="profile")

    def to_api(self) -> dict:
        return {
            "transport_mode": self.transport_mode,
            "age_band": self.age_band,
            "home_area_id": self.home_area_id,
        }
