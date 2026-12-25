"""Prediction orchestration: validation -> model -> persistence -> text."""

from __future__ import annotations

from sqlalchemy import desc

from app.core.errors import ApiError, validation
from app.core.extensions import db
from app.modules.hotspots.grid import cell_center, cell_id_for
from app.modules.hotspots.models import Hotspot
from app.modules.predict.engine import MODEL
from app.modules.predict.models import Prediction

FACTOR_PHRASES = {
    "en": {
        "weather_conditions=rain": "rain",
        "weather_conditions=snow": "snow",
        "weather_conditions=fog": "fog",
        "weather_conditions=wind": "strong wind",
        "light_conditions=dark_lit": "driving after dark",
        "light_conditions=dark_unlit": "unlit roads after dark",
        "light_conditions=dark_unknown": "poor light",
        "road_surface_conditions=wet": "a wet road",
        "road_surface_conditions=snow": "a snowy road",
        "road_surface_conditions=flood": "flooded road",
        "road_type=single_carriageway": "a single carriageway",
        "junction_detail=t_junction": "a T-junction",
        "junction_detail=crossroads": "a crossroads",
        "junction_detail=roundabout": "a roundabout",
        "transport_mode=motorcycle": "riding a motorcycle",
        "transport_mode=bicycle": "cycling",
        "transport_mode=walking": "walking near traffic",
    },
    "ar": {
        "weather_conditions=rain": "المطر",
        "weather_conditions=snow": "الثلج",
        "weather_conditions=fog": "الضباب",
        "weather_conditions=wind": "الرياح القوية",
        "light_conditions=dark_lit": "القيادة بعد الغروب",
        "light_conditions=dark_unlit": "طرق بلا إنارة ليلاً",
        "light_conditions=dark_unknown": "ضعف الإضاءة",
        "road_surface_conditions=wet": "الطريق المبلل",
        "road_surface_conditions=snow": "الطريق المغطى بالثلج",
        "road_surface_conditions=flood": "الطريق المغمور بالمياه",
        "road_type=single_carriageway": "الطريق ذو المسار الواحد",
        "junction_detail=t_junction": "تقاطع T",
        "junction_detail=crossroads": "التقاطع الرباعي",
        "junction_detail=roundabout": "الدوار",
        "transport_mode=motorcycle": "ركوب الدراجة النارية",
        "transport_mode=bicycle": "ركوب الدراجة",
        "transport_mode=walking": "المشي قرب حركة المرور",
    },
}

BAND_TEXT = {
    "en": {
        "safe": "Conditions here look comparatively safe",
        "caution": "Conditions here need extra care",
        "danger": "Conditions here are among the riskiest",
    },
    "ar": {
        "safe": "الظروف هنا أكثر أماناً نسبياً",
        "caution": "الظروف هنا تتطلب حذراً إضافياً",
        "danger": "الظروف هنا من الأخطر",
    },
}


def resolve_location(cell_id: str | None, lat: float | None, lng: float | None):
    if cell_id:
        hotspot = Hotspot.query.filter_by(cell_id=cell_id).first()
        if hotspot:
            return hotspot.center_lat, hotspot.center_lng, hotspot.area_id, cell_id
        try:
            lat_value, lng_value = cell_center(cell_id)
        except (ValueError, TypeError):
            raise validation("cell_id must look like '51.5070:-0.1275'") from None
        return lat_value, lng_value, None, cell_id
    if lat is None or lng is None:
        raise validation("provide cell_id or both lat and lng")
    return lat, lng, None, cell_id_for(lat, lng)


def _explanation(result: dict, locale: str) -> str:
    locale = locale if locale in FACTOR_PHRASES else "en"
    phrases = FACTOR_PHRASES[locale]
    labels = [item["feature"] for item in result.get("factors", []) if item["direction"] == "up"]
    readable = [phrases[label] for label in labels if label in phrases][:2]
    band_text = BAND_TEXT[locale][result["risk_band"]]
    percent = int(round(result["ksi_probability"] * 100))

    disclaimer_ar = "هذه التقديرات إحصائية وليست تنبؤاً بحادث بعينه."
    if locale == "ar":
        if readable:
            reasons_ar = " و".join(readable)
            return (
                f"{band_text}: {reasons_ar} ترفع احتمال أن تكون الإصابة خطيرة "
                f"(نحو {percent}%). {disclaimer_ar}"
            )
        return f"{band_text} (نحو {percent}%). {disclaimer_ar}"
    disclaimer = "These are statistical estimates, not a prediction of a specific crash."
    if readable:
        reasons = " and ".join(readable)
        return (
            f"{band_text}: {reasons} raise the chance that an injury is serious "
            f"(about {percent}%). {disclaimer}"
        )
    return (
        f"{band_text} (about {percent}%). These are statistical estimates, "
        "not a prediction of a specific crash."
    )


CONDITION_FIELDS = (
    ("weather_conditions", "fine"),
    ("road_surface_conditions", "dry"),
    ("light_conditions", "daylight"),
)


def _fill_conditions(
    payload: dict, lat: float, lng: float, date: str | None = None
) -> tuple[dict[str, str], str]:
    """Complete the three condition features the client did not send.

    The client knows where and when, not what the sky is doing. When a feature arrives
    empty we read the forecast for those coordinates and that hour; when the forecast is
    unavailable the documented default stands. Returns the filled values and where they
    came from, so the response can say which.
    """
    from flask import current_app

    from app.modules.predict import weather

    missing = {name for name, _ in CONDITION_FIELDS if payload.get(name) is None}
    if not missing:
        return {}, "request"

    live: dict[str, str] | None = None
    if current_app.config.get("WEATHER_LOOKUP_ENABLED", True):
        live = weather.lookup(
            lat,
            lng,
            payload.get("hour"),
            date,
            ttl=int(current_app.config.get("WEATHER_CACHE_SECONDS", weather.DEFAULT_TTL)),
            timeout=float(current_app.config.get("WEATHER_TIMEOUT_SECONDS", 3)),
        )

    filled: dict[str, str] = {}
    for name, fallback in CONDITION_FIELDS:
        if name in missing:
            filled[name] = (live or {}).get(name) or fallback

    return filled, "forecast" if live else "default"


def condition_preview(lat: float, lng: float, payload: dict, date: str | None = None) -> dict:
    """Score one condition set without persistence.

    Used by the trip planner: the route risk has to answer "how severe would a collision be
    under today's conditions?" without writing a row to `predictions` for every candidate
    route. Missing light/weather/surface are filled from the forecast exactly like `/predict`.
    Returns `{}` when no model and no fallback is available.
    """
    from flask import current_app

    scoring_input = dict(payload)
    filled, conditions_source = _fill_conditions(scoring_input, lat, lng, date)
    scoring_input.update(filled)

    if MODEL.is_loaded:
        result = MODEL.score(scoring_input)
    elif current_app.config.get("MODEL_FALLBACK_ENABLED", True):
        result = MODEL.fallback_score(scoring_input)
    else:
        return {}

    result["conditions_source"] = conditions_source
    result["conditions"] = {name: scoring_input.get(name) for name, _ in CONDITION_FIELDS}
    return result


def predict(
    payload: dict,
    user_id: int | None,
    locale: str = "en",
    persist: bool = True,
    date: str | None = None,
) -> dict:
    from flask import current_app

    lat, lng, area_id, cell_id = resolve_location(
        payload.get("cell_id"), payload.get("lat"), payload.get("lng")
    )
    if payload.get("area_id"):
        area_id = payload["area_id"]

    scoring_input = {
        key: value
        for key, value in payload.items()
        if key not in {"cell_id", "lat", "lng", "area_id"}
    }

    filled, conditions_source = _fill_conditions(scoring_input, lat, lng, date)
    scoring_input.update(filled)

    if MODEL.is_loaded:
        result = MODEL.score(scoring_input)
    elif current_app.config.get("MODEL_FALLBACK_ENABLED", True):
        result = MODEL.fallback_score(scoring_input)
    else:
        raise ApiError(
            "model_unavailable",
            "The severity model is not loaded yet. "
            "Run `python -m flask --app run.py model-reload`.",
            503,
        )

    result["cell_id"] = cell_id
    result["lat"] = round(lat, 6)
    result["lng"] = round(lng, 6)
    result["area_id"] = area_id
    result["conditions_source"] = conditions_source
    result["conditions"] = {name: scoring_input.get(name) for name, _ in CONDITION_FIELDS}
    result["explanation"] = {"en": _explanation(result, "en"), "ar": _explanation(result, "ar")}
    result["explanation_locale"] = locale
    result["explanation_source"] = "template"

    if persist:
        row = Prediction(
            user_id=user_id,
            area_id=area_id,
            input_json={
                **scoring_input,
                "cell_id": cell_id,
                "lat": round(lat, 6),
                "lng": round(lng, 6),
            },
            ksi_probability=result["ksi_probability"],
            risk_score=result["risk_score"],
            risk_band=result["risk_band"],
            top_factors_json=result["factors"],
            model_version=result["model_version"],
            source=result["source"],
        )
        db.session.add(row)
        db.session.commit()
        result["prediction_id"] = row.id
    return result


def best_time(lat: float, lng: float, date: str | None, transport_mode: str, locale: str) -> dict:
    from datetime import date as date_cls

    if date:
        try:
            chosen = date_cls.fromisoformat(date)
        except ValueError:
            raise validation("date must be YYYY-MM-DD") from None
    else:
        chosen = date_cls.today()

    hours = []
    for hour in range(24):
        payload = {
            "lat": lat,
            "lng": lng,
            "hour": hour,
            "day_of_week": chosen.isoweekday(),
            "month": chosen.month,
            "transport_mode": transport_mode,
        }
        result = predict(
            payload, user_id=None, locale=locale, persist=False, date=chosen.isoformat()
        )
        hours.append(
            {
                "hour": hour,
                "ksi_probability": result["ksi_probability"],
                "risk_score": result["risk_score"],
                "risk_band": result["risk_band"],
            }
        )
    ranked = sorted(hours, key=lambda item: item["risk_score"])
    return {
        "date": chosen.isoformat(),
        "transport_mode": transport_mode,
        "hours": hours,
        "safest": ranked[:3],
        "worst": ranked[-3:][::-1],
        "source": MODEL.version if MODEL.is_loaded else "fallback-v1",
    }


def history(user_id: int, page: int, per_page: int):
    query = Prediction.query.filter_by(user_id=user_id).order_by(desc(Prediction.requested_at))
    total = query.count()
    rows = query.limit(per_page).offset((page - 1) * per_page).all()
    meta = {
        "page": page,
        "per_page": per_page,
        "total": total,
        "pages": (total + per_page - 1) // per_page,
    }
    return [row.to_api() for row in rows], meta


def stats_overview() -> dict:
    rows = (
        db.session.query(Prediction.risk_band, db.func.count(Prediction.id))
        .group_by(Prediction.risk_band)
        .all()
    )
    bands = {band: int(count) for band, count in rows}
    total = sum(bands.values())
    return {
        "total": total,
        "bands": {band: bands.get(band, 0) for band in ("safe", "caution", "danger")},
        "model": MODEL.artifact_meta(),
    }
