"""SQLite pragmas, timestamp mixin and json column helper."""

from __future__ import annotations

from datetime import datetime, timezone

from sqlalchemy import event
from sqlalchemy.engine import Engine

from app.core.extensions import db


def utcnow() -> datetime:
    """Naive UTC: SQLAlchemy stores naive datetimes in SQLite, so never mix the two."""
    return datetime.now(timezone.utc).replace(tzinfo=None)


class TimestampsMixin:
    created_at = db.Column(db.DateTime, nullable=False, default=utcnow)
    updated_at = db.Column(db.DateTime, nullable=False, default=utcnow, onupdate=utcnow)


@event.listens_for(Engine, "connect")
def _sqlite_pragmas(dbapi_connection, connection_record):  # pragma: no cover - engine level
    """Foreign keys must be ON for every connection (SQLite default is OFF)."""
    module = dbapi_connection.__class__.__module__
    if "sqlite" not in module:
        return
    cursor = dbapi_connection.cursor()
    cursor.execute("PRAGMA foreign_keys=ON")
    cursor.close()


def enable_wal(app) -> None:
    """WAL for file databases only (in-memory databases reject it)."""
    uri = app.config.get("SQLALCHEMY_DATABASE_URI", "")
    if ":memory:" in uri:
        return
    with app.app_context():
        db.session.execute(db.text("PRAGMA journal_mode=WAL"))
        db.session.commit()
