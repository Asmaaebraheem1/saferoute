"""Jinja admin panel."""

from __future__ import annotations


def register_admin(app) -> None:
    from app.modules.admin.views import admin_bp

    app.register_blueprint(admin_bp)
