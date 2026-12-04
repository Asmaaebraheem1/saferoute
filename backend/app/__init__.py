"""SafeRoute backend - application factory."""

from __future__ import annotations

import uuid

from flask import g, jsonify, request
from flask_openapi3 import Info, OpenAPI
from pydantic import ValidationError

from app.core.config import APP_VERSION, CONFIGS, sqlite_uri
from app.core.errors import ApiError, register_error_handlers
from app.core.extensions import csrf, db, jwt, migrate
from app.core.logging import configure_logging


def _validation_error(e: ValidationError):
    """Map pydantic failures to the documented envelope."""
    details = {}
    for err in e.errors():
        field = ".".join(str(p) for p in err.get("loc", ())) or "body"
        details[field] = err.get("msg", "invalid value")
    response = jsonify(
        {
            "error": {
                "code": "validation_error",
                "message": "Request validation failed",
                "details": details,
            }
        }
    )
    response.status_code = 422
    return response


def create_app(config_name: str | None = None, **overrides) -> OpenAPI:
    """Build the Flask app. No work happens at import time."""
    name = config_name or __import__("os").environ.get("FLASK_ENV", "development")
    if name not in CONFIGS:
        name = "development"

    app = OpenAPI(
        __name__,
        info=Info(title="SafeRoute API", version=APP_VERSION),
        doc_prefix="/api",
        doc_url="/openapi.json",
        validation_error_callback=_validation_error,
    )
    app.config.from_object(CONFIGS[name]())
    app.config.update(overrides)

    # --- guards -----------------------------------------------------------
    app.config["SQLALCHEMY_DATABASE_URI"] = sqlite_uri(app.config["SQLALCHEMY_DATABASE_URI"])
    if app.config.get("OPENROUTER_MODEL") != "openrouter/free":
        raise RuntimeError(
            "OPENROUTER_MODEL must be exactly 'openrouter/free' - paid models are forbidden"
        )
    if name == "production":
        for key in ("SECRET_KEY", "JWT_SECRET_KEY"):
            if not app.config.get(key) or str(app.config[key]).startswith("dev-"):
                raise RuntimeError(f"{key} must be set in production")

    # --- extensions -------------------------------------------------------
    db.init_app(app)
    migrate.init_app(app, db, render_as_batch=True)
    jwt.init_app(app)
    csrf.init_app(app)
    configure_logging(app)

    from app import models  # noqa: F401  (register every model for Alembic)
    from app.api import register_api

    # --- blueprints -------------------------------------------------------
    from app.modules.admin import register_admin

    register_api(app, csrf)
    register_admin(app)

    register_error_handlers(app)
    _register_hooks(app)

    from app.cli import register_cli

    register_cli(app)

    # --- ML artifact (never fatal: a missing model degrades to the documented fallback) ---
    if app.config.get("MODEL_LOAD_ON_BOOT", True):
        from app.modules.predict.engine import load_model_from_config

        try:
            with app.app_context():
                loaded = load_model_from_config(app)
            app.logger.info("severity model loaded: %s", loaded)
        except Exception:  # pragma: no cover - defensive: boot must never fail on the artifact
            app.logger.exception("severity model could not be loaded; fallback rules will be used")
    return app


def _register_hooks(app: OpenAPI) -> None:
    @app.before_request
    def _request_id() -> None:
        g.request_id = request.headers.get("X-Request-ID") or uuid.uuid4().hex[:12]

    @app.after_request
    def _headers(response):
        response.headers["X-Request-ID"] = getattr(g, "request_id", "-")
        response.headers["X-Content-Type-Options"] = "nosniff"
        response.headers["X-Frame-Options"] = "SAMEORIGIN"
        response.headers["Referrer-Policy"] = "same-origin"
        return response

    @app.errorhandler(ApiError)
    def _api_error(exc: ApiError):
        return exc.to_response()
