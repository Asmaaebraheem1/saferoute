"""Registration, login, refresh rotation and profile updates."""

from __future__ import annotations

from datetime import timedelta

from flask import current_app
from flask_jwt_extended import create_access_token, create_refresh_token, decode_token

from app.core.db import utcnow
from app.core.errors import ApiError, conflict, forbidden, not_found, validation
from app.core.extensions import db
from app.core.security import fingerprint, hash_password, validate_password, verify_password
from app.modules.areas.models import Area
from app.modules.auth.models import DriverProfile, RefreshToken, User


def _tokens_for(user: User) -> dict:
    claims = {"role": user.role, "email": user.email}
    access = create_access_token(identity=str(user.id), additional_claims=claims)
    refresh = create_refresh_token(identity=str(user.id), additional_claims=claims)
    expires_at = utcnow() + timedelta(seconds=int(current_app.config["JWT_REFRESH_TOKEN_EXPIRES"]))
    db.session.add(
        RefreshToken(user_id=user.id, token_hash=fingerprint(refresh), expires_at=expires_at)
    )
    db.session.commit()
    return {
        "access_token": access,
        "refresh_token": refresh,
        "token_type": "Bearer",
        "expires_in": int(current_app.config["JWT_ACCESS_TOKEN_EXPIRES"]),
    }


def _public_user(user: User) -> dict:
    payload = user.to_api()
    payload["transport_mode"] = user.profile.transport_mode if user.profile else "car"
    payload["age_band"] = user.profile.age_band if user.profile else "25-34"
    payload["home_area_id"] = user.profile.home_area_id if user.profile else None
    return payload


def register(data: dict) -> dict:
    problems = validate_password(data["password"])
    if problems:
        raise validation("Password needs " + ", ".join(problems))
    email = data["email"].strip().lower()
    if User.query.filter_by(email=email).first():
        raise conflict("An account with this email already exists")

    user = User(
        email=email,
        password_hash=hash_password(data["password"]),
        display_name=data["display_name"].strip(),
        role="driver",
        locale=data["locale"],
    )
    user.profile = DriverProfile(
        transport_mode=data.get("transport_mode", "car"),
        age_band=data.get("age_band", "25-34"),
    )
    db.session.add(user)
    db.session.commit()

    payload = _tokens_for(user)
    return {"user": _public_user(user), **payload}


def login(data: dict) -> dict:
    email = data["email"].strip().lower()
    user = User.query.filter_by(email=email).first()
    if not user or not verify_password(data["password"], user.password_hash):
        raise ApiError("invalid_credentials", "Email or password is incorrect", 401)
    if not user.is_active:
        raise forbidden("This account is deactivated")
    user.last_login_at = utcnow()
    db.session.commit()
    payload = _tokens_for(user)
    return {"user": _public_user(user), **payload}


def refresh(raw_refresh: str) -> dict:
    """Rotate: the presented refresh token must match a usable stored fingerprint."""
    if not raw_refresh:
        raise ApiError("invalid_token", "Refresh token is missing", 401)
    try:
        claims = decode_token(raw_refresh)
    except Exception:
        raise ApiError("invalid_token", "Refresh token is invalid or expired", 401) from None

    user = db.session.get(User, int(claims["sub"]))
    if not user or not user.is_active:
        raise forbidden("Account is not active")

    row = RefreshToken.query.filter_by(token_hash=fingerprint(raw_refresh)).first()
    if not row or not row.is_usable():
        raise ApiError("invalid_token", "Refresh token expired or already used", 401)

    row.revoked_at = utcnow()
    db.session.commit()
    payload = _tokens_for(user)
    return {"user": _public_user(user), **payload}


def logout(user_id: int, raw_refresh: str | None) -> None:
    if not raw_refresh:
        return
    row = RefreshToken.query.filter_by(token_hash=fingerprint(raw_refresh), user_id=user_id).first()
    if row and row.revoked_at is None:
        row.revoked_at = utcnow()
        db.session.commit()


def me(user_id: int) -> dict:
    user = db.session.get(User, user_id)
    if not user:
        raise not_found("User")
    return _public_user(user)


def update_me(user_id: int, data: dict) -> dict:
    user = db.session.get(User, user_id)
    if not user:
        raise not_found("User")
    if data.get("display_name"):
        user.display_name = data["display_name"].strip()
    if data.get("locale"):
        user.locale = data["locale"]
    profile = user.profile or DriverProfile(user_id=user.id)
    if data.get("transport_mode"):
        profile.transport_mode = data["transport_mode"]
    if data.get("age_band"):
        profile.age_band = data["age_band"]
    if data.get("home_area_id") is not None:
        area = db.session.get(Area, data["home_area_id"])
        if not area:
            raise validation("home_area_id does not exist")
        profile.home_area_id = area.id
    user.profile = profile
    db.session.commit()
    return _public_user(user)


def forgot_password(email: str) -> None:
    """Never reveal whether the account exists; the demo has no mailer."""
    user = User.query.filter_by(email=email.strip().lower()).first()
    if user:
        current_app.logger.info(
            "password reset requested for user %s (no mailer configured)", user.id
        )
