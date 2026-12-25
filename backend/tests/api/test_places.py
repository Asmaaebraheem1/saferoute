"""Areas, hotspots and reports."""

from __future__ import annotations


def test_areas_list_paginates(client):
    data = client.get("/api/v1/areas?per_page=5").get_json()
    assert data["meta"]["total"] == 12
    assert len(data["data"]) == 5
    assert data["meta"]["pages"] == 3
    first = data["data"][0]
    assert first["stats"]["collisions"] > 0
    assert 0 <= first["stats"]["ksi_rate"] <= 1
    assert first["stats"]["dangerous_cells"] >= 0
    assert first["stats"]["worst_risk_index"] is not None
    assert "night_collisions" in first["stats"] and "rain_collisions" in first["stats"]


def test_areas_search_matches_english_and_arabic(client):
    by_code = client.get("/api/v1/areas?q=camden").get_json()["data"]
    assert by_code and by_code[0]["code"] == "london-camden"
    arabic = client.get("/api/v1/areas?q=كامدن&locale=ar").get_json()["data"]
    assert arabic and arabic[0]["name"] == "كامدن"
    english_name = client.get("/api/v1/areas?q=كامدن&locale=en").get_json()["data"]
    assert english_name and english_name[0]["name"] == "Camden"


def test_area_detail_has_stats(client):
    data = client.get("/api/v1/areas/1").get_json()["data"]
    assert data["code"] == "london-camden"
    assert data["stats"]["collisions"] > 0
    assert 0 <= data["stats"]["ksi_rate"] <= 1


def test_area_detail_404(client):
    response = client.get("/api/v1/areas/9999")
    assert response.status_code == 404
    assert response.get_json()["error"]["code"] == "not_found"


def test_area_compare(client):
    data = client.get("/api/v1/areas/compare?a=1&b=2").get_json()["data"]
    assert data["verdict"]["safer"] in {"a", "b", "similar"}
    assert "difference" in data["verdict"]
    # The cards and rows render the real stats, not the stat-less list payload.
    for side in ("a", "b"):
        stats = data[side]["stats"]
        assert stats["collisions"] > 0
        assert stats["dangerous_cells"] >= 1
        assert 0 <= stats["night_ksi_rate"] <= 1
        assert 0 <= stats["rain_ksi_rate"] <= 1
        assert 0 < stats["night_collisions"] <= stats["collisions"]
        assert 0 < stats["rain_collisions"] <= stats["collisions"]


def test_area_compare_with_mode_uses_mode_rates(client):
    car = client.get("/api/v1/areas/compare?a=1&b=2&mode=car").get_json()["data"]
    walk = client.get("/api/v1/areas/compare?a=1&b=2&mode=walking").get_json()["data"]
    assert car["verdict"]["basis"] == "mode_ksi_rate"
    assert car["verdict"]["mode"] == "car"
    for side in ("a", "b"):
        stats = car[side]["stats"]
        assert stats["mode"] == "car"
        assert 0 < stats["mode_collisions"] <= stats["collisions"]
        assert 0 <= stats["mode_ksi_rate"] <= 1
    assert walk["a"]["stats"]["mode"] == "walking"
    # Car and walking injuries are different sets of collisions, so the numbers move.
    assert (
        car["a"]["stats"]["mode_collisions"] != walk["a"]["stats"]["mode_collisions"]
        or car["a"]["stats"]["mode_ksi_rate"] != walk["a"]["stats"]["mode_ksi_rate"]
    )


def test_area_detail_accepts_mode(client):
    data = client.get("/api/v1/areas/1?mode=bicycle").get_json()["data"]
    assert data["stats"]["mode"] == "bicycle"
    assert "mode_ksi_rate" in data["stats"]


def test_area_compare_rejects_unknown_mode(client):
    response = client.get("/api/v1/areas/compare?a=1&b=2&mode=spaceship")
    assert response.status_code == 422


def test_area_compare_rejects_same_area(client):
    assert client.get("/api/v1/areas/compare?a=1&b=1").status_code == 422


def test_hotspots_geojson_shape(client):
    data = client.get("/api/v1/hotspots?limit=10").get_json()["data"]
    assert data["type"] == "FeatureCollection"
    assert data["count"] <= 10
    feature = data["features"][0]
    assert feature["geometry"]["type"] == "Point"
    assert feature["properties"]["risk_band"] in {"safe", "caution", "danger"}


def test_hotspots_filters(client):
    danger = client.get("/api/v1/hotspots?min_risk=90&limit=200").get_json()["data"]
    assert all(feature["properties"]["risk_index"] >= 90 for feature in danger["features"])
    bbox = client.get("/api/v1/hotspots?bbox=51.4,-0.2,51.6,0.0").get_json()["data"]
    assert all(51.4 <= f["geometry"]["coordinates"][1] <= 51.6 for f in bbox["features"])


def test_hotspot_detail_and_timeline(client):
    cell = client.get("/api/v1/hotspots?limit=1").get_json()["data"]["features"][0]["properties"][
        "cell_id"
    ]
    detail = client.get(f"/api/v1/hotspots/{cell}")
    assert detail.status_code == 200
    assert detail.get_json()["data"]["cell_id"] == cell
    timeline = client.get(f"/api/v1/hotspots/{cell}/timeline").get_json()["data"]
    assert timeline["points"]
    assert {"year", "risk_index", "collisions"} <= set(timeline["points"][0])


def test_hotspot_missing_cell_is_404(client):
    assert client.get("/api/v1/hotspots/0.0000:0.0000").status_code == 404


def test_hotspot_bad_bbox_is_422(client):
    assert client.get("/api/v1/hotspots?bbox=nope").status_code == 422


def test_area_report(client):
    data = client.get("/api/v1/reports/area/1").get_json()["data"]
    assert data["scope"] == "area"
    assert data["totals"]["collisions"] > 0
    assert data["by_hour"]
    assert len(data["top_cells"]) <= 5


def test_weekly_report_requires_auth(client):
    assert client.get("/api/v1/reports/weekly").status_code == 401


def test_weekly_report_payload(client, auth):
    data = client.get("/api/v1/reports/weekly", headers=auth).get_json()["data"]
    assert data["scope"] == "weekly"
    assert len(data["by_day"]) == 7
    assert data["tips"]
