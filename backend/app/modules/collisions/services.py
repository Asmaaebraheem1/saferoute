"""Read-only collision aggregates (no writes from the app)."""

from __future__ import annotations

from datetime import timedelta

from sqlalchemy import func

from app.core.db import utcnow
from app.core.extensions import db
from app.modules.collisions.models import Collision


def recent(area_id: int | None = None, limit: int = 10) -> list[dict]:
    query = Collision.query
    if area_id:
        query = query.filter(Collision.area_id == area_id)
    rows = query.order_by(Collision.occurred_at.desc()).limit(limit).all()
    return [row.to_api() for row in rows]


def by_hour(area_id: int | None = None, year: int | None = None) -> list[dict]:
    query = db.session.query(
        Collision.hour,
        func.count(Collision.id),
        func.sum(db.case((Collision.ksi.is_(True), 1), else_=0)),
    )
    if area_id:
        query = query.filter(Collision.area_id == area_id)
    if year:
        query = query.filter(Collision.year == year)
    rows = query.group_by(Collision.hour).order_by(Collision.hour).all()
    return [
        {"hour": int(hour), "collisions": int(total or 0), "ksi": int(ksi or 0)}
        for hour, total, ksi in rows
    ]


def by_severity(area_id: int | None = None, since_days: int | None = None) -> list[dict]:
    query = db.session.query(Collision.severity, func.count(Collision.id))
    if area_id:
        query = query.filter(Collision.area_id == area_id)
    if since_days:
        query = query.filter(Collision.occurred_at >= utcnow() - timedelta(days=since_days))
    rows = query.group_by(Collision.severity).all()
    return [{"severity": sev, "count": int(count)} for sev, count in rows]


def totals(area_id: int | None = None) -> dict:
    query = db.session.query(
        func.count(Collision.id), func.sum(db.case((Collision.ksi.is_(True), 1), else_=0))
    )
    if area_id:
        query = query.filter(Collision.area_id == area_id)
    total, ksi = query.one()
    total, ksi = int(total or 0), int(ksi or 0)
    return {"collisions": total, "ksi": ksi, "ksi_rate": round(ksi / total, 3) if total else 0.0}


def cell_severity(cell_id: str) -> dict:
    rows = (
        db.session.query(Collision.severity, func.count(Collision.id))
        .filter(Collision.cell_id == cell_id)
        .group_by(Collision.severity)
        .all()
    )
    counts = {sev: int(count) for sev, count in rows}
    total = sum(counts.values())
    ksi = counts.get("serious", 0) + counts.get("fatal", 0)
    return {
        "cell_id": cell_id,
        "collisions": total,
        "by_severity": counts,
        "ksi_rate": round(ksi / total, 3) if total else 0.0,
    }
