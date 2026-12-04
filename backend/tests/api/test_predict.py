"""Prediction endpoints, including the no-artifact fallback path."""

from __future__ import annotations

PAYLOAD = {
    "lat": 51.5074,
    "lng": -0.1278,
    "hour": 23,
    "day_of_week": 5,
    "light_conditions": "dark_unlit",
    "weather_conditions": "rain",
    "road_surface_conditions": "wet",
    "speed_limit": 60,
    "transport_mode": "motorcycle",
}


def test_predict_returns_model_output(client):
    response = client.post("/api/v1/predict", json=PAYLOAD)
    assert response.status_code == 200
    data = response.get_json()["data"]
    assert 0 <= data["ksi_probability"] <= 1
    assert data["risk_band"] in {"safe", "caution", "danger"}
    assert data["source"] in {"model", "fallback"}
    assert data["factors"]
    assert data["explanation"]["ar"]
    assert data["cell_id"]


def test_shipped_artifact_serves_the_prediction(client):
    """The committed demo model must be what answers on a clean clone."""
    data = client.post("/api/v1/predict", json=PAYLOAD).get_json()["data"]
    assert data["source"] == "model"
    assert data["model_version"] != "fallback-v1"
    assert data["risk_score"] == round(data["ksi_probability"] * 100, 1)
    assert data["threshold"] > 0


def test_risk_band_follows_the_threshold_and_bands(client):
    data = client.post("/api/v1/predict", json=PAYLOAD).get_json()["data"]
    score = data["risk_score"]
    expected = "danger" if score >= 65 else "caution" if score >= 35 else "safe"
    assert data["risk_band"] == expected


def test_predict_risky_beats_calm(client):
    calm = {
        "lat": 51.5074,
        "lng": -0.1278,
        "hour": 12,
        "light_conditions": "daylight",
        "weather_conditions": "fine",
        "road_surface_conditions": "dry",
        "speed_limit": 20,
        "transport_mode": "car",
    }
    risky = client.post("/api/v1/predict", json=PAYLOAD).get_json()["data"]
    safe = client.post("/api/v1/predict", json=calm).get_json()["data"]
    assert risky["risk_score"] > safe["risk_score"]


def test_predict_requires_location(client):
    response = client.post("/api/v1/predict", json={"hour": 10})
    assert response.status_code == 422


def test_predict_accepts_cell_id(client):
    cell = client.get("/api/v1/hotspots?limit=1").get_json()["data"]["features"][0]["properties"][
        "cell_id"
    ]
    response = client.post("/api/v1/predict", json={"cell_id": cell, "hour": 8})
    assert response.status_code == 200
    assert response.get_json()["data"]["cell_id"] == cell


def test_predict_rejects_unknown_enum(client):
    response = client.post("/api/v1/predict", json={**PAYLOAD, "weather_conditions": "hail"})
    assert response.status_code == 422


def test_predict_stores_history_for_authenticated_user(client, auth):
    first = client.post("/api/v1/predict", json=PAYLOAD, headers=auth).get_json()["data"]
    assert first["prediction_id"]
    history = client.get("/api/v1/predict/history", headers=auth).get_json()
    assert history["meta"]["total"] >= 1
    detail = client.get(f"/api/v1/predict/{first['prediction_id']}", headers=auth)
    assert detail.status_code == 200
    assert detail.get_json()["data"]["input"]["hour"] == 23


def test_predict_detail_is_owner_scoped(client, auth, app):
    other = client.post(
        "/api/v1/auth/register",
        json={
            "email": "other.predict@example.com",
            "password": "secret123",
            "display_name": "Other",
        },
    ).get_json()["data"]
    created = client.post(
        "/api/v1/predict",
        json=PAYLOAD,
        headers={"Authorization": f"Bearer {other['access_token']}"},
    ).get_json()["data"]
    assert (
        client.get(f"/api/v1/predict/{created['prediction_id']}", headers=auth).status_code == 404
    )


def test_best_time_returns_24_hours(client):
    data = client.get("/api/v1/predict/best-time?lat=51.5&lng=-0.12&date=2026-12-05").get_json()[
        "data"
    ]
    assert len(data["hours"]) == 24
    assert data["date"] == "2026-12-05"
    assert len(data["safest"]) == 3


def test_best_time_requires_coordinates(client):
    assert client.get("/api/v1/predict/best-time").status_code == 422


def test_predict_503_when_model_missing_and_fallback_off(client, app):
    app.config["MODEL_FALLBACK_ENABLED"] = False
    from app.modules.predict.engine import MODEL

    was_loaded = MODEL.is_loaded
    artifact = MODEL._artifact
    MODEL._artifact = None
    try:
        response = client.post("/api/v1/predict", json=PAYLOAD)
        assert response.status_code == 503
        assert response.get_json()["error"]["code"] == "model_unavailable"
    finally:
        MODEL._artifact = artifact
        assert MODEL.is_loaded is was_loaded
        app.config["MODEL_FALLBACK_ENABLED"] = True
