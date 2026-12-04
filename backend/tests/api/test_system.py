"""Health, meta and the OpenAPI document."""

from __future__ import annotations


def test_health_reports_db_and_model(client):
    response = client.get("/api/v1/health")
    assert response.status_code == 200
    data = response.get_json()["data"]
    assert data["status"] == "ok"
    assert data["db"] == "ok"
    assert "loaded" in data["model"]


def test_meta_lists_enums_and_limits(client):
    data = client.get("/api/v1/meta").get_json()["data"]
    assert data["app"]["name"] == "SafeRoute"
    assert data["enums"]["transport_modes"][0] == "car"
    assert data["bands"]["danger"] == 65
    assert data["limits"]["per_page_max"] == 50


def test_openapi_document_is_served(client):
    response = client.get("/api/openapi.json")
    assert response.status_code == 200
    spec = response.get_json()
    assert "/api/v1/predict" in spec["paths"]
    assert spec["info"]["title"] == "SafeRoute API"


def test_unknown_api_route_uses_error_envelope(client):
    response = client.get("/api/v1/does-not-exist")
    assert response.status_code == 404
    assert response.get_json()["error"]["code"] == "not_found"


def test_validation_errors_follow_the_envelope(client):
    response = client.post("/api/v1/predict", json={"hour": 99, "lat": 51.5, "lng": -0.1})
    assert response.status_code == 422
    body = response.get_json()
    assert body["error"]["code"] == "validation_error"
    assert "hour" in body["error"]["details"]
