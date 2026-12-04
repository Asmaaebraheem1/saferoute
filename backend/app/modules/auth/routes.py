"""Auth endpoints."""

from __future__ import annotations

from flask import current_app, request
from flask_jwt_extended import get_jwt_identity, jwt_required
from flask_openapi3 import APIBlueprint, Tag

from app.core.rate_limit import limiter
from app.core.responses import created, no_content, ok
from app.modules.auth import services
from app.modules.auth.schemas import ForgotBody, LoginBody, RefreshBody, RegisterBody, UpdateMeBody

bp = APIBlueprint("auth", __name__, url_prefix="/api/v1/auth")


@bp.post("/register", tags=[Tag(name="auth")], summary="Create a driver account")
def register(body: RegisterBody):
    return created(services.register(body.model_dump()))


@bp.post("/login", tags=[Tag(name="auth")], summary="Email + password login")
def login(body: LoginBody):
    limiter.hit(
        f"login:{request.remote_addr or 'unknown'}",
        current_app.config["LOGIN_RATE_LIMIT_PER_MINUTE"],
        60,
    )
    return ok(services.login(body.model_dump()))


@bp.post("/refresh", tags=[Tag(name="auth")], summary="Rotate the token pair")
@jwt_required(refresh=True)
def refresh(body: RefreshBody):
    token = body.refresh_token or request.headers.get("Authorization", "").replace("Bearer ", "")
    return ok(services.refresh(token))


@bp.post("/logout", tags=[Tag(name="auth")], summary="Revoke a refresh token")
@jwt_required()
def logout(body: RefreshBody):
    services.logout(int(get_jwt_identity()), body.refresh_token)
    return no_content()


@bp.get("/me", tags=[Tag(name="auth")], summary="Current user + profile")
@jwt_required()
def me():
    return ok(services.me(int(get_jwt_identity())))


@bp.patch("/me", tags=[Tag(name="auth")], summary="Update profile")
@jwt_required()
def update_me(body: UpdateMeBody):
    return ok(services.update_me(int(get_jwt_identity()), body.model_dump(exclude_none=True)))


@bp.post("/forgot-password", tags=[Tag(name="auth")], summary="Always 204 (no enumeration)")
def forgot_password(body: ForgotBody):
    services.forgot_password(body.email)
    return no_content()
