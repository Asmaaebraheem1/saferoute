"""Alert endpoints plus /sos."""

from __future__ import annotations

from flask import request
from flask_jwt_extended import get_jwt_identity, jwt_required, verify_jwt_in_request
from flask_openapi3 import APIBlueprint, Tag
from pydantic import BaseModel

from app.core.pagination import page_args
from app.core.responses import no_content, ok
from app.modules.alerts import services
from app.modules.alerts.schemas import SosBody

bp = APIBlueprint("alerts", __name__, url_prefix="/api/v1/alerts")
sos_bp = APIBlueprint("sos", __name__, url_prefix="/api/v1/sos")


class AlertPath(BaseModel):
    alert_id: int


def _locale() -> str:
    raw = (request.args.get("locale") or request.headers.get("X-Locale") or "en").lower()
    return raw if raw in {"en", "ar"} else "en"


@bp.get("", tags=[Tag(name="alerts")], summary="My alerts")
@jwt_required()
def list_alerts():
    page, per_page = page_args()
    unread_only = request.args.get("unread") in {"1", "true", "yes"}
    items, meta = services.list_alerts(
        int(get_jwt_identity()), unread_only, page, per_page, _locale()
    )
    return ok(items, meta=meta)


@bp.patch("/<int:alert_id>/read", tags=[Tag(name="alerts")], summary="Mark one read")
@jwt_required()
def mark_read(path: AlertPath):
    services.mark_read(int(get_jwt_identity()), path.alert_id)
    return no_content()


@bp.post("/read-all", tags=[Tag(name="alerts")], summary="Mark all read")
@jwt_required()
def mark_all():
    services.mark_all_read(int(get_jwt_identity()))
    return no_content()


@sos_bp.post("", tags=[Tag(name="sos")], summary="Record a SOS press and return dial numbers")
def sos(body: SosBody):
    verify_jwt_in_request(optional=True)
    identity = get_jwt_identity()
    return ok(services.record_sos(int(identity) if identity else None, body.model_dump()))
