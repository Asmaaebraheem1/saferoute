"""Weekly digest and area report built from stored aggregates."""

from __future__ import annotations

from datetime import date, timedelta

from sqlalchemy import func

from app.core.errors import not_found, validation
from app.core.extensions import db
from app.modules.areas.models import Area
from app.modules.collisions.models import Collision
from app.modules.collisions.services import totals
from app.modules.hotspots.models import Hotspot


def _week_range(week_of: str | None) -> tuple[date, date]:
    if week_of:
        try:
            start = date.fromisoformat(week_of)
        except ValueError:
            raise validation("week_of must be YYYY-MM-DD") from None
    else:
        today = date.today()
        start = today - timedelta(days=today.isoweekday() - 1)
    return start, start + timedelta(days=6)


def weekly(user_id: int | None, week_of: str | None, locale: str) -> dict:
    start, end = _week_range(week_of)
    rows = (
        db.session.query(Collision.day_of_week, func.count(Collision.id))
        .filter(Collision.occurred_at >= start, Collision.occurred_at < end + timedelta(days=1))
        .group_by(Collision.day_of_week)
        .all()
    )
    by_day = {day: int(count) for day, count in rows}
    worst = Hotspot.query.order_by(Hotspot.risk_index.desc(), Hotspot.period_year.desc()).first()
    top_area = (
        db.session.query(Area.id, Area.name_en, Area.name_ar, func.count(Collision.id))
        .join(Collision, Collision.area_id == Area.id)
        .filter(Collision.occurred_at >= start, Collision.occurred_at < end + timedelta(days=1))
        .group_by(Area.id)
        .order_by(func.count(Collision.id).desc())
        .first()
    )
    total = sum(by_day.values())
    return {
        "scope": "weekly",
        "period_start": start.isoformat(),
        "period_end": end.isoformat(),
        "totals": totals(),
        "week_collisions": total,
        "by_day": [{"day_of_week": day, "collisions": by_day.get(day, 0)} for day in range(1, 8)],
        "worst_cell": worst.to_api(locale) if worst else None,
        "busiest_area": (
            {
                "id": top_area[0],
                "name": top_area[2] if locale == "ar" else top_area[1],
                "collisions": int(top_area[3]),
            }
            if top_area
            else None
        ),
        "tips": _tips(locale),
    }


def _tips(locale: str) -> list[str]:
    if locale == "ar":
        return [
            "خفّف السرعة داخل الخلايا عالية الخطورة.",
            "في الليل والمطر يكون احتمال الإصابة الخطيرة أعلى.",
            "استخدم زر أفضل وقت للانطلاق لتجنب ساعات الذروة.",
        ]
    return [
        "Slow down inside the high-risk cells.",
        "Darkness and rain raise the chance of a serious injury.",
        "Use best time to leave to avoid the peak hours.",
    ]


def area_report(area_id: int, year: int | None, locale: str) -> dict:
    area = db.session.get(Area, area_id)
    if not area:
        raise not_found("Area")

    latest_year = (
        db.session.query(func.max(Collision.year)).filter(Collision.area_id == area_id).scalar()
    )
    chosen_year = year or (int(latest_year) if latest_year else None)

    severity_rows = (
        db.session.query(Collision.severity, func.count(Collision.id))
        .filter(Collision.area_id == area_id, Collision.year == chosen_year)
        .group_by(Collision.severity)
        .all()
    )
    by_severity = {severity: int(count) for severity, count in severity_rows}

    hour_rows = (
        db.session.query(Collision.hour, func.count(Collision.id))
        .filter(Collision.area_id == area_id, Collision.year == chosen_year)
        .group_by(Collision.hour)
        .order_by(Collision.hour)
        .all()
    )
    cells = (
        Hotspot.query.filter_by(area_id=area_id, period_year=chosen_year)
        .order_by(Hotspot.risk_index.desc())
        .limit(5)
        .all()
    )
    total = sum(by_severity.values())
    ksi = by_severity.get("serious", 0) + by_severity.get("fatal", 0)

    return {
        "scope": "area",
        "area": area.to_api(locale),
        "year": chosen_year,
        "totals": {
            "collisions": total,
            "ksi": ksi,
            "ksi_rate": round(ksi / total, 3) if total else 0.0,
        },
        "by_severity": [
            {"severity": key, "count": value} for key, value in sorted(by_severity.items())
        ],
        "by_hour": [{"hour": int(hour), "collisions": int(count)} for hour, count in hour_rows],
        "top_cells": [cell.to_api(locale) for cell in cells],
    }
