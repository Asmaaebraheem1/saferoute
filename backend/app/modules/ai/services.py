"""AI explanations. The numbers are always taken from the ML result."""

from __future__ import annotations

import hashlib
import re
from datetime import datetime, timezone

from sqlalchemy import func

from app.core.db import utcnow
from app.core.errors import not_found, validation
from app.core.extensions import db
from app.modules.ai import client
from app.modules.ai.models import AiUsage
from app.modules.predict.models import Prediction

SYSTEM_PROMPT = (
    "You write short, calm road-safety explanations for a mobile app called SafeRoute. "
    "You are given an already computed probability and a factor list. Never invent numbers, "
    "never change the probability, never promise that a crash will or will not happen. "
    "Two or three sentences, plain language, no markdown, no lists. "
    "Say clearly that it is a statistical estimate about how serious an injury would be if a "
    "collision happened there, not a prediction that the user will crash."
)

_cache: dict[str, dict] = {}
CACHE_TTL_SECONDS = 900


def tokens_used_today() -> int:
    start = datetime.now(timezone.utc).replace(hour=0, minute=0, second=0, microsecond=0)
    used = (
        db.session.query(
            func.coalesce(func.sum(AiUsage.prompt_tokens), 0),
            func.coalesce(func.sum(AiUsage.completion_tokens), 0),
        )
        .filter(AiUsage.created_at >= start)
        .one()
    )
    return int(used[0] or 0) + int(used[1] or 0)


def _record(
    purpose: str,
    prompt: str,
    completion,
    user_id: int | None,
    status: str | None = None,
    error_code: str | None = None,
) -> None:
    db.session.add(
        AiUsage(
            user_id=user_id,
            purpose=purpose,
            prompt_hash=hashlib.sha256(prompt.encode("utf-8")).hexdigest(),
            model="openrouter/free",
            prompt_tokens=getattr(completion, "prompt_tokens", None),
            completion_tokens=getattr(completion, "completion_tokens", None),
            latency_ms=getattr(completion, "latency_ms", None),
            status=status or getattr(completion, "status", "ok"),
            error_code=error_code or getattr(completion, "error_code", None),
        )
    )
    db.session.commit()


def template_text(result: dict, locale: str) -> str:
    from app.modules.predict.services import _explanation

    return _explanation(result, locale)


def _prompt_for(result: dict, locale: str) -> str:
    factors = (
        ", ".join(
            f"{item['feature']} ({item['direction']} {item['contribution']:+.3f})"
            for item in result.get("factors", [])
        )
        or "no strong factors"
    )
    percent = round(result["ksi_probability"] * 100)
    language = "Arabic" if locale == "ar" else "English"
    return (
        f"Language: {language}.\n"
        f"Risk band: {result['risk_band']}.\n"
        f"Probability that an injury would be serious or fatal (KSI): {percent}%.\n"
        f"Factor contributions (log-odds): {factors}.\n"
        f"Model version: {result.get('model_version')}. Source: {result.get('source')}.\n"
        "Explain what drives this estimate and one concrete thing the driver can change."
    )


def _contradicts(text: str, percent: int) -> bool:
    """Reject text that states a different percentage than the model produced."""
    found = re.findall(r"(\d{1,3})\s*%", text)
    return any(abs(int(value) - percent) > 1 for value in found)


def explain(user_id: int | None, body: dict) -> dict:
    locale = body.get("locale", "en")
    if locale not in {"en", "ar"}:
        raise validation("locale must be 'en' or 'ar'")

    result = None
    prediction_id = body.get("prediction_id")
    if prediction_id:
        row = db.session.get(Prediction, int(prediction_id))
        if not row:
            raise not_found("Prediction")
        result = {
            "ksi_probability": row.ksi_probability,
            "risk_band": row.risk_band,
            "risk_score": row.risk_score,
            "factors": row.top_factors_json or [],
            "model_version": row.model_version,
            "source": row.source,
        }
    elif body.get("payload"):
        from app.modules.predict import services as predict_services

        result = predict_services.predict(
            body["payload"], user_id=user_id, locale=locale, persist=False
        )
    else:
        raise validation("provide prediction_id or payload")

    payload_repr = sorted((body.get("payload") or {}).items())
    cache_key = hashlib.sha256(
        f"{prediction_id or ''}:{payload_repr!s}:{locale}:{result['ksi_probability']}".encode()
    ).hexdigest()
    cached = _cache.get(cache_key)
    if cached and (utcnow() - cached["at"]).total_seconds() < CACHE_TTL_SECONDS:
        return {**cached["value"], "cached": True}

    prompt = _prompt_for(result, locale)
    percent = round(result["ksi_probability"] * 100)
    try:
        completion = client.complete(SYSTEM_PROMPT, prompt, purpose="explanation")
    except client.AiDisabled as exc:
        _record("explanation", prompt, None, user_id, status=exc.code, error_code=exc.code)
        value = {
            "text": template_text(result, locale),
            "locale": locale,
            "model": "template",
            "cached": False,
            "fallback": True,
            "reason": exc.code,
        }
        return value

    if completion.ok and not _contradicts(completion.text, percent):
        _record("explanation", prompt, completion, user_id)
        value = {
            "text": completion.text,
            "locale": locale,
            "model": completion.model,
            "cached": False,
            "fallback": False,
        }
    else:
        _record("explanation", prompt, completion, user_id, status=completion.status or "error")
        value = {
            "text": template_text(result, locale),
            "locale": locale,
            "model": "template",
            "cached": False,
            "fallback": True,
            "reason": completion.error_code or "contradiction",
        }

    _cache[cache_key] = {"at": utcnow(), "value": value}
    return value


def admin_answer(question: str) -> dict:
    """Small helper for the admin assistant box (text only, no data writes)."""
    prompt = (
        "Answer as a data assistant for an admin of a road-safety dashboard. "
        "Use only the numbers provided; if a number is missing say you do not have it.\n\n"
        f"Question: {question}"
    )
    try:
        completion = client.complete(SYSTEM_PROMPT, prompt, purpose="admin_assistant")
    except client.AiDisabled as exc:
        return {"text": "", "fallback": True, "reason": exc.code}
    if not completion.ok:
        return {"text": "", "fallback": True, "reason": completion.error_code or "empty"}
    _record("admin_assistant", prompt, completion, None)
    return {"text": completion.text, "fallback": False, "model": completion.model}
