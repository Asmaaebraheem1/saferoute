"""ML runtime: artifact loading, scoring, fallback and error paths."""

from __future__ import annotations

import json
from pathlib import Path

import pytest

from app.modules.predict.engine import MODEL, SeverityModel, risk_band

BASE_PAYLOAD = {
    "hour": 14,
    "day_of_week": 3,
    "transport_mode": "car",
    "age_band": "35-44",
    "light_conditions": "daylight",
    "weather_conditions": "fine",
    "road_surface_conditions": "dry",
    "road_type": "dual_carriageway",
    "junction_detail": "not_at_junction",
    "speed_limit": 30,
}


def test_risk_band_thresholds():
    assert risk_band(10) == "safe"
    assert risk_band(35) == "caution"
    assert risk_band(64.9) == "caution"
    assert risk_band(65) == "danger"


def test_fallback_is_bounded_and_explained():
    risky = {
        **BASE_PAYLOAD,
        "hour": 23,
        "light_conditions": "dark_unlit",
        "weather_conditions": "rain",
    }
    calm = dict(BASE_PAYLOAD)
    risky_result = SeverityModel.fallback_score(risky)
    calm_result = SeverityModel.fallback_score(calm)
    assert risky_result["source"] == "fallback"
    assert 0 < risky_result["risk_score"] <= 100
    assert risky_result["risk_score"] > calm_result["risk_score"]
    assert risky_result["factors"]


def test_load_missing_file_reports_error(tmp_path):
    model = SeverityModel()
    assert model.load(tmp_path / "nope.json") is False
    assert model.is_loaded is False
    assert model.status()["error"]


def test_load_rejects_unknown_schema(tmp_path):
    path = tmp_path / "bad.json"
    path.write_text(json.dumps({"schema": "other", "intercept": 0, "terms": []}))
    model = SeverityModel()
    assert model.load(path) is False
    assert "schema" in model.status()["error"]


def test_score_requires_loaded_artifact():
    model = SeverityModel()
    with pytest.raises(RuntimeError):
        model.score(BASE_PAYLOAD)


def test_trained_artifact_scores_and_explains():
    model = SeverityModel()
    artifact = Path(__file__).resolve().parents[2] / "models" / "severity_ksi.json"
    if not artifact.exists():
        pytest.skip("no artifact in the repository")
    assert model.load(artifact) is True
    result = model.score(BASE_PAYLOAD)
    assert result["source"] == "model"
    assert 0 <= result["ksi_probability"] <= 1
    assert result["risk_band"] in {"safe", "caution", "danger"}
    assert len(result["factors"]) <= 4
    assert all(item["direction"] in {"up", "down"} for item in result["factors"])


def test_session_model_is_loaded(app):
    with app.app_context():
        assert MODEL.is_loaded is True
        assert MODEL.version != "none"
