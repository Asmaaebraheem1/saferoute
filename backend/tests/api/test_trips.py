"""Trips, saved places, alerts and SOS."""

from __future__ import annotations

PLAN = {
    "origin": {"lat": 51.5074, "lng": -0.1278, "area_id": 1},
    "destination": {"lat": 51.5194, "lng": -0.1020, "area_id": 4},
    "transport_mode": "car",
}


PLAN_WITH_CONDITIONS = {
    **PLAN,
    "hour": 14,
    "day_of_week": 5,
    "month": 12,
    "age_band": "25-34",
    "road_type": "single_carriageway",
}


def test_plan_returns_two_sorted_routes(client):
    data = client.post("/api/v1/trips/plan", json=PLAN).get_json()["data"]
    assert len(data["routes"]) == 2
    assert data["routes"][0]["label"] == "safest"
    assert data["routes"][0]["risk_score"] <= data["routes"][1]["risk_score"]
    assert data["routes"][0]["geometry"]["type"] == "LineString"
    assert data["condition"] is None
    assert data["routes"][0]["risk_score"] == data["routes"][0]["hotspot_risk"]


def test_plan_blends_current_conditions_into_route_risk(client):
    data = client.post("/api/v1/trips/plan", json=PLAN_WITH_CONDITIONS).get_json()["data"]
    condition = data["condition"]
    assert condition is not None
    assert 0 < condition["ksi_probability"] < 1
    assert condition["model_version"]
    assert set(condition["conditions"]) == {
        "light_conditions",
        "road_surface_conditions",
        "weather_conditions",
    }
    for route in data["routes"]:
        expected = round(min(100.0, 0.6 * route["hotspot_risk"] + 0.4 * route["condition_risk"]), 1)
        assert route["risk_score"] == expected
        assert route["condition_risk"] == condition["risk_score"]


def test_plan_condition_risk_follows_transport_and_hour(client):
    day_car = client.post(
        "/api/v1/trips/plan", json={**PLAN_WITH_CONDITIONS, "hour": 14}
    ).get_json()["data"]["condition"]
    night_bike = client.post(
        "/api/v1/trips/plan",
        json={**PLAN_WITH_CONDITIONS, "hour": 23, "transport_mode": "motorcycle"},
    ).get_json()["data"]["condition"]
    assert night_bike["risk_score"] > day_car["risk_score"]


def test_plan_persists_a_trip_for_logged_in_users(client, auth):
    data = client.post("/api/v1/trips/plan", json=PLAN, headers=auth).get_json()["data"]
    assert data["trip"]["id"]
    assert len(data["trip"]["routes"]) == 2


def test_public_endpoints_treat_a_stale_token_as_guest(app, client):
    """An expired/invalid bearer token must not break guest-allowed endpoints (#2)."""
    from datetime import timedelta

    from flask_jwt_extended import create_access_token

    with app.app_context():
        expired = create_access_token(identity="1", expires_delta=timedelta(seconds=-5))
    stale = {"Authorization": f"Bearer {expired}"}
    garbage = {"Authorization": "Bearer not-a-jwt"}

    plan = client.post("/api/v1/trips/plan", json=PLAN_WITH_CONDITIONS, headers=stale)
    assert plan.status_code == 200
    body = plan.get_json()["data"]
    assert body.get("trip") is None
    assert body["condition"] is not None

    assert client.post("/api/v1/trips/plan", json=PLAN, headers=garbage).status_code == 200

    predict = client.post(
        "/api/v1/predict",
        json={"lat": 51.5074, "lng": -0.1278, "hour": 14},
        headers=stale,
    )
    assert predict.status_code == 200

    sos = client.post("/api/v1/sos", json={}, headers=garbage)
    assert sos.status_code == 200
    assert sos.get_json()["data"]["recorded"] is True

    # Required-auth endpoints still reject the same token.
    assert client.get("/api/v1/trips", headers=stale).status_code == 401
    assert client.get("/api/v1/saved-places", headers=garbage).status_code == 422


def test_start_trip_and_summary(client, auth):
    started = client.post(
        "/api/v1/trips",
        json={"origin_area_id": 1, "dest_area_id": 2, "transport_mode": "car"},
        headers=auth,
    )
    assert started.status_code == 201
    trip = started.get_json()["data"]
    summary = client.get(f"/api/v1/trips/{trip['id']}/summary", headers=auth).get_json()["data"]
    assert summary["headline_en"]
    assert summary["headline_ar"]


def test_trip_state_machine(client, auth):
    trip = client.post(
        "/api/v1/trips",
        json={"origin_area_id": 1, "dest_area_id": 2},
        headers=auth,
    ).get_json()["data"]
    active = client.patch(f"/api/v1/trips/{trip['id']}", json={"status": "active"}, headers=auth)
    assert active.status_code == 200
    completed = client.patch(
        f"/api/v1/trips/{trip['id']}", json={"status": "completed"}, headers=auth
    )
    assert completed.status_code == 200
    again = client.patch(f"/api/v1/trips/{trip['id']}", json={"status": "active"}, headers=auth)
    assert again.status_code == 409


def test_trip_is_owner_scoped(client, auth):
    trip = client.post(
        "/api/v1/trips", json={"origin_area_id": 1, "dest_area_id": 3}, headers=auth
    ).get_json()["data"]
    stranger = client.post(
        "/api/v1/auth/register",
        json={"email": "stranger@example.com", "password": "secret123", "display_name": "Stranger"},
    ).get_json()["data"]
    response = client.get(
        f"/api/v1/trips/{trip['id']}",
        headers={"Authorization": f"Bearer {stranger['access_token']}"},
    )
    assert response.status_code == 403


def test_trip_list_filters_by_status(client, auth):
    data = client.get("/api/v1/trips?status=completed", headers=auth).get_json()
    assert data["meta"]["total"] >= 1
    assert all(item["status"] == "completed" for item in data["data"])


def test_saved_places_crud(client, auth):
    created = client.post(
        "/api/v1/saved-places", json={"label": "Office", "lat": 51.5, "lng": -0.11}, headers=auth
    )
    assert created.status_code == 201
    place = created.get_json()["data"]
    assert place["area_id"] is not None
    bad_area = client.post(
        "/api/v1/saved-places",
        json={"label": "Nowhere", "lat": 51.5, "lng": -0.11, "area_id": 9999},
        headers=auth,
    )
    assert bad_area.status_code == 422
    duplicate = client.post(
        "/api/v1/saved-places", json={"label": "Office", "lat": 51.5, "lng": -0.11}, headers=auth
    )
    assert duplicate.status_code == 409
    listed = client.get("/api/v1/saved-places", headers=auth).get_json()["data"]
    assert any(item["id"] == place["id"] for item in listed)
    assert client.delete(f"/api/v1/saved-places/{place['id']}", headers=auth).status_code == 204
    assert client.delete(f"/api/v1/saved-places/{place['id']}", headers=auth).status_code == 404


def test_alerts_read_flow(client, auth):
    data = client.get("/api/v1/alerts", headers=auth).get_json()
    assert data["meta"]["total"] >= 1
    alert_id = data["data"][0]["id"]
    assert client.patch(f"/api/v1/alerts/{alert_id}/read", headers=auth).status_code == 204
    assert client.post("/api/v1/alerts/read-all", headers=auth).status_code == 204
    unread = client.get("/api/v1/alerts?unread=true", headers=auth).get_json()
    assert unread["meta"]["unread"] == 0


def test_alert_locale_switch(client, auth):
    english = client.get("/api/v1/alerts?locale=en", headers=auth).get_json()["data"]
    arabic = client.get("/api/v1/alerts?locale=ar", headers=auth).get_json()["data"]
    assert english[0]["title"] != arabic[0]["title"]


def test_sos_returns_dial_numbers(client, auth):
    data = client.post("/api/v1/sos", json={"lat": 51.5, "lng": -0.1}, headers=auth).get_json()[
        "data"
    ]
    assert data["dial"] == ["999", "112"]
    assert data["alert_id"]
    assert data["message_ar"]


def test_sos_works_for_guests(client):
    data = client.post("/api/v1/sos", json={}).get_json()["data"]
    assert data["recorded"] is True
    assert data["alert_id"] is None
