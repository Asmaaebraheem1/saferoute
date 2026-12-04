"""AI explanation endpoint."""

from __future__ import annotations

from flask import current_app
from flask_jwt_extended import get_jwt_identity, verify_jwt_in_request
from flask_openapi3 import APIBlueprint, Tag

from app.core.rate_limit import identity_key, limiter
from app.core.responses import ok
from app.modules.ai import services
from app.modules.ai.schemas import ExplainBody

bp = APIBlueprint("ai", __name__, url_prefix="/api/v1/ai")


@bp.post(
    "/explain", tags=[Tag(name="ai")], summary="Plain-language explanation (OpenRouter or template)"
)
def explain(body: ExplainBody):
    limiter.hit(identity_key("ai"), current_app.config["AI_RATE_LIMIT_PER_HOUR"], 3600)
    verify_jwt_in_request(optional=True)
    identity = get_jwt_identity()
    return ok(services.explain(int(identity) if identity else None, body.model_dump()))
