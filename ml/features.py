"""Design matrix + artifact terms, driven by backend/models/features.json.

The JSON contract is the single source of truth: training builds columns from it,
and the backend rebuilds the same linear scorecard from the exported `terms`.
"""

from __future__ import annotations

import json
from pathlib import Path

import numpy as np
import pandas as pd

REPO_ROOT = Path(__file__).resolve().parents[1]
SPEC_PATH = REPO_ROOT / "backend" / "models" / "features.json"


def load_spec(path: Path | None = None) -> dict:
    return json.loads((path or SPEC_PATH).read_text(encoding="utf-8"))


def _values(spec_input: dict) -> list:
    if "values" in spec_input:
        return list(spec_input["values"])
    if spec_input["name"] == "day_of_week":
        return list(range(1, 8))
    if spec_input["name"] == "hour":
        return list(range(0, 24))
    return []


class DesignEncoder:
    """Fit on the training split only (centre/scale never see test rows)."""

    def __init__(self, spec: dict) -> None:
        self.spec = spec
        self.inputs = spec["inputs"]
        self.center: dict[str, float] = {}
        self.scale: dict[str, float] = {}
        self.columns: list[tuple[str, str, str | None]] = []  # (column, kind, feature/value)

    def _build_columns(self) -> None:
        self.columns = []
        for item in self.inputs:
            name = item["name"]
            encoding = item.get("encoding")
            if encoding == "cyclic":
                self.columns.append((f"{name}_sin", "cyclic", name))
                self.columns.append((f"{name}_cos", "cyclic", name))
            elif encoding == "numeric":
                self.columns.append((name, "numeric", name))
            else:
                for value in _values(item):
                    self.columns.append((f"{name}={value}", "categorical", f"{name}={value}"))

    def fit(self, frame: pd.DataFrame) -> "DesignEncoder":
        self._build_columns()
        for item in self.inputs:
            if item.get("encoding") == "numeric":
                series = pd.to_numeric(frame[item["name"]], errors="coerce").dropna()
                self.center[item["name"]] = float(series.mean()) if len(series) else 0.0
                self.scale[item["name"]] = float(series.std(ddof=0)) if len(series) else 1.0
                if not self.scale[item["name"]]:
                    self.scale[item["name"]] = 1.0
        return self

    def transform(self, frame: pd.DataFrame) -> np.ndarray:
        matrix = np.zeros((len(frame), len(self.columns)), dtype=float)
        for index, item in enumerate(self.inputs):
            name = item["name"]
            encoding = item.get("encoding")
            if encoding == "cyclic":
                period = float(item.get("period", 24))
                values = pd.to_numeric(frame[name], errors="coerce").fillna(0).to_numpy(dtype=float)
                angle = 2 * np.pi * values / period
                matrix[:, self._col_index(f"{name}_sin")] = np.sin(angle)
                matrix[:, self._col_index(f"{name}_cos")] = np.cos(angle)
            elif encoding == "numeric":
                values = pd.to_numeric(frame[name], errors="coerce")
                filled = values.fillna(self.center[name]).to_numpy(dtype=float)
                matrix[:, self._col_index(name)] = (filled - self.center[name]) / self.scale[name]
            else:
                series = frame[name].astype(str)
                for value in _values(item):
                    match = series == str(value)
                    matrix[:, self._col_index(f"{name}={value}")] = match.to_numpy(dtype=float)
        return matrix

    def _col_index(self, column: str) -> int:
        for index, (name, _kind, _value) in enumerate(self.columns):
            if name == column:
                return index
        raise KeyError(column)

    @property
    def feature_names(self) -> list[str]:
        return [name for name, _kind, _value in self.columns]

    def terms(self, coefficients: np.ndarray) -> list[dict]:
        """Convert fitted coefficients into the JSON scorecard the backend reads."""
        terms: list[dict] = []
        weights = {name: float(coefficients[i]) for i, (name, _k, _v) in enumerate(self.columns)}

        for item in self.inputs:
            name = item["name"]
            encoding = item.get("encoding")
            if encoding == "cyclic":
                terms.append(
                    {
                        "feature": name,
                        "kind": "cyclic",
                        "period": int(item.get("period", 24)),
                        "w_sin": round(weights.get(f"{name}_sin", 0.0), 6),
                        "w_cos": round(weights.get(f"{name}_cos", 0.0), 6),
                        "missing_weight": 0.0,
                    }
                )
            elif encoding == "numeric":
                terms.append(
                    {
                        "feature": name,
                        "kind": "numeric",
                        "weight": round(weights.get(name, 0.0), 6),
                        "center": round(self.center.get(name, 0.0), 4),
                        "scale": round(self.scale.get(name, 1.0), 4),
                        "missing_weight": 0.0,
                    }
                )
            else:
                for value in _values(item):
                    column = f"{name}={value}"
                    terms.append(
                        {
                            "feature": name,
                            "kind": "categorical",
                            "value": value,
                            "weight": round(weights.get(column, 0.0), 6),
                            "else_weight": 0.0,
                        }
                    )
        return terms


def split_years(frame: pd.DataFrame, test_year: int) -> tuple[pd.DataFrame, pd.DataFrame, pd.DataFrame]:
    frame = frame.copy()
    if "year" not in frame.columns:
        frame["year"] = 2025
    years = sorted(int(year) for year in frame["year"].dropna().unique())
    if len(years) < 3:
        # not enough years: contiguous 60/20/20 split, still time ordered
        ordered = frame.sort_values("year" if "year" in frame else frame.index.name)
        cut_a, cut_b = int(len(ordered) * 0.6), int(len(ordered) * 0.8)
        return ordered.iloc[:cut_a], ordered.iloc[cut_a:cut_b], ordered.iloc[cut_b:]

    fit_years = [year for year in years if year < test_year - 1]
    calib_years = [year for year in years if year == test_year - 1] or [fit_years[-1]]
    test_years = [year for year in years if year >= test_year] or [years[-1]]
    fit = frame[frame["year"].isin(fit_years)]
    calib = frame[frame["year"].isin(calib_years)]
    test = frame[frame["year"].isin(test_years)]
    return fit, calib, test
