"""Live weather for the place and hour being scored.

The feature contract has always declared `weather_conditions`, `road_surface_conditions`
and `light_conditions`, and the model has weights for all three - but the journey check
never sent them, so they fell back to `fine` / `dry` / `daylight`. That meant a 22:00
trip told the model it was daylight, and a storm told it the road was dry.

This module closes that gap without asking the user anything. It reads the forecast for
the coordinates from Open-Meteo, which needs no API key, and translates its WMO codes into
the three enums the model was trained on. Everything here is best-effort: if the service is
slow, offline or returns something unexpected, `lookup` returns None and the caller keeps
its documented defaults - a forecast is an enhancement, never a reason for a 500.
"""

from __future__ import annotations

import math
import time
from datetime import date as date_cls
from typing import Any

import httpx

API_URL = "https://api.open-meteo.com/v1/forecast"

# WMO 4677 weather codes, as documented by Open-Meteo.
_CODE_TO_WEATHER: dict[int, str] = {
    0: "fine",    # clear sky
    1: "fine",    # mainly clear
    2: "fine",    # partly cloudy
    3: "fine",    # overcast
    45: "fog",
    48: "fog",    # depositing rime fog
    51: "rain",   # light drizzle
    53: "rain",
    55: "rain",
    56: "rain",   # freezing drizzle
    57: "rain",
    61: "rain",   # light rain
    63: "rain",
    65: "rain",
    66: "rain",   # freezing rain
    67: "rain",
    71: "snow",   # light snow
    73: "snow",
    75: "snow",
    77: "snow",   # snow grains
    80: "rain",   # rain showers
    81: "rain",
    82: "rain",
    85: "snow",   # snow showers
    86: "snow",
    95: "rain",   # thunderstorm
    96: "rain",
    99: "rain",
}

# Open-Meteo reports wind in km/h. Below this it is not the "strong wind" category the
# training data used (STATS19 had a separate code for high winds); above it, it is.
WIND_STRONG_KMH = 40.0

#: how long a forecast for one (lat, lng, date) is reused, in seconds
DEFAULT_TTL = 900

_cache: dict[tuple[float, float, str], tuple[float, dict[str, Any]]] = {}


def weather_from_code(code: Any) -> str:
    """Map a WMO weather code onto the model's weather enum."""
    try:
        return _CODE_TO_WEATHER[int(code)]
    except (TypeError, ValueError, KeyError):
        return "fine"


def surface_from_weather(weather: str, precipitation: Any = None) -> str:
    """What the road is like, given the sky. Derived, not observed - the contract has no
    road-surface sensor, so the sky is the only evidence there is."""
    if weather == "snow":
        return "snow"
    if weather == "rain":
        return "wet"
    try:
        if precipitation is not None and float(precipitation) > 0.1:
            return "wet"
    except (TypeError, ValueError):
        pass
    return "dry"


def light_from_day_flag(flag: Any) -> str:
    """Daylight or not, from Open-Meteo's `is_day` flag (1 = day, 0 = night).

    The service knows whether the sun is up; it does not know street lighting, and the
    training data distinguished lit from unlit roads. So at night the honest answer is
    `dark_unknown` rather than guessing between the two. `hour` is a feature in its own
    right, so a night trip still scores as a night trip.
    """
    return "daylight" if flag == 1 else "dark_unknown"


def _cache_key(lat: float, lng: float, day: str) -> tuple[float, float, str]:
    # ~1 km grid: the forecast does not change across a street.
    return (round(lat, 2), round(lng, 2), day)


def _fetch_day(lat: float, lng: float, day: str, timeout: float) -> dict[int, dict[str, Any]] | None:
    """One hourly forecast for the day, keyed by hour. None on any failure."""
    params = {
        "latitude": f"{lat:.4f}",
        "longitude": f"{lng:.4f}",
        "hourly": "weather_code,is_day,wind_speed_10m,precipitation",
        "timezone": "auto",
        "start_date": day,
        "end_date": day,
    }
    try:
        response = httpx.get(API_URL, params=params, timeout=timeout)
        response.raise_for_status()
        hourly = (response.json() or {}).get("hourly") or {}
    except (httpx.HTTPError, ValueError, TypeError):
        return None

    times = hourly.get("time") or []
    codes = hourly.get("weather_code") or []
    is_day = hourly.get("is_day") or []
    winds = hourly.get("wind_speed_10m") or []
    rains = hourly.get("precipitation") or []

    hours: dict[int, dict[str, Any]] = {}
    for index, stamp in enumerate(times):
        try:
            hour = int(str(stamp)[11:13])
        except (TypeError, ValueError):
            continue
        code = codes[index] if index < len(codes) else None
        weather = weather_from_code(code)
        wind = winds[index] if index < len(winds) else None
        if weather == "fine" and isinstance(wind, (int, float)) and wind >= WIND_STRONG_KMH:
            weather = "wind"
        day_flag = is_day[index] if index < len(is_day) else None
        light = light_from_day_flag(day_flag)
        rain = rains[index] if index < len(rains) else None
        hours[hour] = {
            "weather_conditions": weather,
            "road_surface_conditions": surface_from_weather(weather, rain),
            "light_conditions": light,
        }
    return hours or None


def lookup(
    lat: float,
    lng: float,
    hour: int | None = None,
    date: str | None = None,
    *,
    ttl: int = DEFAULT_TTL,
    timeout: float = 3.0,
) -> dict[str, str] | None:
    """Conditions for this place and hour, or None if the forecast is unavailable.

    Returns the three feature names the caller is expected to fill:
    `weather_conditions`, `road_surface_conditions` and `light_conditions`.
    """
    try:
        lat_f = float(lat)
        lng_f = float(lng)
    except (TypeError, ValueError):
        return None
    if not (-90 <= lat_f <= 90 and -180 <= lng_f <= 180):
        return None

    day = date or date_cls.today().isoformat()
    key = _cache_key(lat_f, lng_f, day)
    now = time.monotonic()

    cached = _cache.get(key)
    if cached and cached[0] > now:
        return _pick(cached[1], hour)

    hours = _fetch_day(lat_f, lng_f, day, timeout)
    if hours is None:
        return None

    _cache[key] = (now + ttl, hours)
    return _pick(hours, hour)


def _pick(hours: dict[int, dict[str, Any]], hour: int | None) -> dict[str, str] | None:
    if hour is None:
        hour = 12
    try:
        hour_i = int(hour) % 24
    except (TypeError, ValueError):
        hour_i = 12
    return hours.get(hour_i) or hours.get(sorted(hours)[0])


def clear_cache() -> None:
    _cache.clear()


def _sanity() -> bool:  # pragma: no cover - keeps the module cheap to import in tests
    return math.isfinite(WIND_STRONG_KMH)
