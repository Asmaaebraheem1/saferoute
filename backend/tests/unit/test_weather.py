"""The live-forecast lookup behind weather / road surface / light conditions."""

from __future__ import annotations

import pytest

from app.modules.predict import weather


@pytest.fixture(autouse=True)
def _clean_cache():
    weather.clear_cache()
    yield
    weather.clear_cache()


def test_weather_codes_map_to_the_training_enum():
    assert weather.weather_from_code(0) == "fine"
    assert weather.weather_from_code(3) == "fine"
    assert weather.weather_from_code(45) == "fog"
    assert weather.weather_from_code(61) == "rain"
    assert weather.weather_from_code(71) == "snow"
    assert weather.weather_from_code(95) == "rain"


def test_unknown_code_falls_back_to_fine():
    assert weather.weather_from_code(None) == "fine"
    assert weather.weather_from_code(9999) == "fine"
    assert weather.weather_from_code("nonsense") == "fine"


def test_road_surface_follows_the_sky():
    assert weather.surface_from_weather("rain") == "wet"
    assert weather.surface_from_weather("snow") == "snow"
    assert weather.surface_from_weather("fine") == "dry"
    assert weather.surface_from_weather("fog") == "dry"
    assert weather.surface_from_weather("fine", precipitation=0.8) == "wet"


def test_light_only_claims_what_the_forecast_knows():
    assert weather.light_from_day_flag(1) == "daylight"
    assert weather.light_from_day_flag(0) == "dark_unknown"
    assert weather.light_from_day_flag(None) == "dark_unknown"


def test_lookup_rejects_impossible_coordinates():
    assert weather.lookup(200, 0, 12) is None
    assert weather.lookup(0, 400, 12) is None
    assert weather.lookup("abc", 0, 12) is None


def test_lookup_returns_none_when_the_network_fails(monkeypatch):
    def boom(*args, **kwargs):
        raise weather.httpx.ConnectError("offline")

    monkeypatch.setattr(weather.httpx, "get", boom)
    assert weather.lookup(51.5, -0.12, 12) is None


def test_lookup_reads_the_hourly_block(monkeypatch):
    payload = {
        "hourly": {
            "time": [f"2026-12-05T{h:02d}:00" for h in range(24)],
            "weather_code": [0] * 24,
            "is_day": [1 if 6 <= h < 18 else 0 for h in range(24)],
            "wind_speed_10m": [10] * 24,
            "precipitation": [0] * 24,
        }
    }

    class FakeResponse:
        def raise_for_status(self):
            return None

        def json(self):
            return payload

    monkeypatch.setattr(weather.httpx, "get", lambda *a, **k: FakeResponse())

    night = weather.lookup(51.5074, -0.1278, 23)
    assert night == {
        "weather_conditions": "fine",
        "road_surface_conditions": "dry",
        "light_conditions": "dark_unknown",
    }

    day = weather.lookup(51.5074, -0.1278, 12)
    assert day["light_conditions"] == "daylight"


def test_strong_wind_becomes_the_wind_category(monkeypatch):
    payload = {
        "hourly": {
            "time": [f"2026-12-05T{h:02d}:00" for h in range(24)],
            "weather_code": [0] * 24,
            "is_day": [1] * 24,
            "wind_speed_10m": [55] * 24,
            "precipitation": [0] * 24,
        }
    }

    class FakeResponse:
        def raise_for_status(self):
            return None

        def json(self):
            return payload

    monkeypatch.setattr(weather.httpx, "get", lambda *a, **k: FakeResponse())
    result = weather.lookup(51.5074, -0.1278, 12)
    assert result["weather_conditions"] == "wind"


def test_forecast_is_cached_per_cell_and_day(monkeypatch):
    calls = {"n": 0}
    payload = {
        "hourly": {
            "time": [f"2026-12-05T{h:02d}:00" for h in range(24)],
            "weather_code": [63] * 24,
            "is_day": [1] * 24,
            "wind_speed_10m": [10] * 24,
            "precipitation": [1.2] * 24,
        }
    }

    class FakeResponse:
        def raise_for_status(self):
            return None

        def json(self):
            return payload

    def counting_get(*args, **kwargs):
        calls["n"] += 1
        return FakeResponse()

    monkeypatch.setattr(weather.httpx, "get", counting_get)

    assert weather.lookup(51.5074, -0.1278, 12)["weather_conditions"] == "rain"
    assert weather.lookup(51.5074, -0.1278, 13)["weather_conditions"] == "rain"
    assert weather.lookup(51.5074, -0.1278, 14)["weather_conditions"] == "rain"
    assert calls["n"] == 1, "the 24-hour block should be fetched once, not per hour"


def test_predict_fills_conditions_from_the_forecast(client, app, monkeypatch):
    """A request that omits the conditions gets them from the lookup, and says so."""
    app.config["WEATHER_LOOKUP_ENABLED"] = True

    monkeypatch.setattr(
        "app.modules.predict.weather.lookup",
        lambda *a, **k: {
            "weather_conditions": "rain",
            "road_surface_conditions": "wet",
            "light_conditions": "dark_unknown",
        },
    )

    response = client.post(
        "/api/v1/predict",
        json={"lat": 51.5074, "lng": -0.1278, "hour": 23, "transport_mode": "car"},
    )
    assert response.status_code == 200
    data = response.get_json()["data"]
    assert data["conditions_source"] == "forecast"
    assert data["conditions"]["weather_conditions"] == "rain"
    assert data["conditions"]["road_surface_conditions"] == "wet"
    assert data["conditions"]["light_conditions"] == "dark_unknown"


def test_an_explicit_condition_is_not_overwritten(client, app, monkeypatch):
    app.config["WEATHER_LOOKUP_ENABLED"] = True
    monkeypatch.setattr(
        "app.modules.predict.weather.lookup",
        lambda *a, **k: {
            "weather_conditions": "rain",
            "road_surface_conditions": "wet",
            "light_conditions": "dark_unknown",
        },
    )

    response = client.post(
        "/api/v1/predict",
        json={
            "lat": 51.5074,
            "lng": -0.1278,
            "hour": 12,
            "weather_conditions": "snow",
            "road_surface_conditions": "snow",
            "light_conditions": "daylight",
        },
    )
    data = response.get_json()["data"]
    assert data["conditions_source"] == "request"
    assert data["conditions"]["weather_conditions"] == "snow"


def test_conditions_fall_back_when_the_forecast_is_unavailable(client, app):
    app.config["WEATHER_LOOKUP_ENABLED"] = True

    def offline(*args, **kwargs):
        raise weather.httpx.ConnectError("offline")

    import app.modules.predict.weather as weather_module

    original = weather_module.httpx.get
    weather_module.httpx.get = offline
    try:
        response = client.post(
            "/api/v1/predict",
            json={"lat": 51.5074, "lng": -0.1278, "hour": 23},
        )
    finally:
        weather_module.httpx.get = original

    assert response.status_code == 200, "a missing forecast must never fail the request"
    data = response.get_json()["data"]
    assert data["conditions_source"] == "default"
    assert data["conditions"] == {
        "weather_conditions": "fine",
        "road_surface_conditions": "dry",
        "light_conditions": "daylight",
    }
