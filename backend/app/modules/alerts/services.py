"""Alerts and the SOS record."""

from __future__ import annotations

from sqlalchemy import desc

from app.core.errors import forbidden, not_found
from app.core.extensions import db
from app.modules.alerts.models import Alert


def list_alerts(user_id: int, unread_only: bool, page: int, per_page: int, locale: str):
    query = Alert.query.filter_by(user_id=user_id)
    if unread_only:
        query = query.filter_by(is_read=False)
    query = query.order_by(desc(Alert.created_at))
    total = query.count()
    rows = query.limit(per_page).offset((page - 1) * per_page).all()
    meta = {
        "page": page,
        "per_page": per_page,
        "total": total,
        "pages": (total + per_page - 1) // per_page,
        "unread": Alert.query.filter_by(user_id=user_id, is_read=False).count(),
    }
    return [row.to_api(locale) for row in rows], meta


def mark_read(user_id: int, alert_id: int) -> None:
    row = db.session.get(Alert, alert_id)
    if not row:
        raise not_found("Alert")
    if row.user_id != user_id:
        raise forbidden("This alert belongs to another account")
    if not row.is_read:
        row.is_read = True
        db.session.commit()


def mark_all_read(user_id: int) -> int:
    updated = Alert.query.filter_by(user_id=user_id, is_read=False).update({"is_read": True})
    db.session.commit()
    return int(updated or 0)


SOS_EN = "Your live location was recorded in the app. Call 999 (UK) or 112 (EU) if anyone is hurt."
SOS_AR = "تم تسجيل موقعك الحالي في التطبيق. اتصل بـ 999 أو 112 إذا كان هناك مصابون."


def record_sos(user_id: int | None, data: dict) -> dict:
    alert_id = None
    if user_id:
        row = Alert(
            user_id=user_id,
            kind="system",
            title_en="Emergency button used",
            title_ar="تم استخدام زر الطوارئ",
            body_en=SOS_EN,
            body_ar=SOS_AR,
        )
        db.session.add(row)
        db.session.commit()
        alert_id = row.id
    return {
        "recorded": True,
        "alert_id": alert_id,
        "dial": ["999", "112"],
        "location": {"lat": data.get("lat"), "lng": data.get("lng")},
        "message_en": SOS_EN,
        "message_ar": SOS_AR,
    }
