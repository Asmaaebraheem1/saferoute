"""The artifact must stay consistent with the feature contract.

This is the parity check that can run without pandas/sklearn: every term the engine
will read must exist in `models/features.json`, every declared value must have a
term, and the term count must match the declared design width.
"""

from __future__ import annotations

import json
from pathlib import Path

import pytest

MODELS = Path(__file__).resolve().parents[2] / "models"
SPEC = json.loads((MODELS / "features.json").read_text(encoding="utf-8"))
ARTIFACT_PATH = MODELS / "severity_ksi.json"


def _values(item: dict) -> list:
    """One-hot values only — numeric features list allowed values too, but score as one term."""
    if item["encoding"] == "numeric":
        return []
    if "values" in item:
        return list(item["values"])
    if item["name"] == "day_of_week":
        return list(range(1, 8))
    return []


def test_spec_declares_only_request_features():
    names = [item["name"] for item in SPEC["inputs"]]
    assert names == sorted(set(names), key=names.index)
    assert "number_of_casualties" in SPEC["excluded_leakage"]
    assert "number_of_casualties" not in names


def test_spec_has_no_duplicate_values():
    for item in SPEC["inputs"]:
        values = _values(item)
        assert len(values) == len(set(values)), item["name"]


@pytest.mark.skipif(not ARTIFACT_PATH.exists(), reason="no artifact committed yet")
def test_artifact_matches_the_contract():
    artifact = json.loads(ARTIFACT_PATH.read_text(encoding="utf-8"))
    declared = {item["name"]: item for item in SPEC["inputs"]}
    terms = artifact["terms"]

    expected_width = 0
    for item in SPEC["inputs"]:
        if item["encoding"] == "cyclic":
            # one term carrying sin/cos weights
            expected_width += 1
        elif item["encoding"] == "numeric":
            expected_width += 1
        else:
            expected_width += len(_values(item))
    assert len(terms) == expected_width

    seen_features = {term["feature"] for term in terms}
    assert seen_features <= set(declared)

    for term in terms:
        item = declared[term["feature"]]
        if term["kind"] == "categorical":
            assert term["value"] in _values(item)
            assert -5 < float(term["weight"]) < 5
        elif term["kind"] == "numeric":
            assert float(term["scale"]) > 0
        else:
            assert term["period"] == item.get("period", 24)


@pytest.mark.skipif(not ARTIFACT_PATH.exists(), reason="no artifact committed yet")
def test_artifact_metadata_is_consistent():
    artifact = json.loads(ARTIFACT_PATH.read_text(encoding="utf-8"))
    metadata = json.loads((MODELS / "metadata.json").read_text(encoding="utf-8"))
    assert artifact["schema"] == "saferoute.severity.v1"
    assert artifact["version"] == metadata["version"]
    assert artifact["algorithm"] == "logistic_regression"
    assert 0 < artifact["threshold"] < 1
    assert artifact["metrics"]["n"] == metadata["rows"]["test"]
    assert metadata["metrics"]["test"]["recall"] >= 0.5
    assert "lightgbm" in metadata["comparison"] or "random_forest" in metadata["comparison"]
