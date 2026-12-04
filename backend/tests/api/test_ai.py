"""AI explanations fall back to templates, never fail the request."""

from __future__ import annotations

PAYLOAD = {"lat": 51.5, "lng": -0.12, "hour": 22, "weather_conditions": "rain"}


def test_explain_without_key_uses_template(client, app):
    app.config["OPENROUTER_API_KEY"] = ""
    response = client.post("/api/v1/ai/explain", json={"payload": PAYLOAD, "locale": "en"})
    assert response.status_code == 200
    data = response.get_json()["data"]
    assert data["fallback"] is True
    assert data["model"] == "template"
    assert data["text"]


def test_explain_arabic_template(client, app):
    app.config["OPENROUTER_API_KEY"] = ""
    data = client.post("/api/v1/ai/explain", json={"payload": PAYLOAD, "locale": "ar"}).get_json()[
        "data"
    ]
    assert data["locale"] == "ar"
    assert any("\u0600" <= char <= "\u06ff" for char in data["text"])


def test_explain_by_prediction_id(client, auth, app):
    app.config["OPENROUTER_API_KEY"] = ""
    created = client.post("/api/v1/predict", json=PAYLOAD, headers=auth).get_json()["data"]
    data = client.post(
        "/api/v1/ai/explain", json={"prediction_id": created["prediction_id"], "locale": "en"}
    ).get_json()["data"]
    assert data["text"]


def test_explain_requires_input(client):
    assert client.post("/api/v1/ai/explain", json={"locale": "en"}).status_code == 422


def test_explain_unknown_prediction_is_404(client):
    assert client.post("/api/v1/ai/explain", json={"prediction_id": 999999}).status_code == 404


def test_contradiction_guard_rejects_invented_numbers():
    from app.modules.ai.services import _contradicts

    assert _contradicts("about 41% of crashes", 41) is False
    assert _contradicts("about 90% of crashes", 41) is True
