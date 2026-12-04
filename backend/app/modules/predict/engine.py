"""Pure-Python inference for the KSI severity model.

The numbers come from a JSON artifact produced by `ml/train_severity.py`.
No numpy, pandas, scikit-learn or network call is used here: the artifact is a
linear scorecard (intercept + per-term weights), so scoring is arithmetic.
"""

from __future__ import annotations

import hashlib
import json
import math
import threading
from pathlib import Path

from app.core.config import BASE_DIR

ARTIFACT_SCHEMA = "saferoute.severity.v1"
CAUTION_AT = 35.0
DANGER_AT = 65.0


def risk_band(score: float) -> str:
    if score >= DANGER_AT:
        return "danger"
    if score >= CAUTION_AT:
        return "caution"
    return "safe"


def _sigmoid(z: float) -> float:
    if z >= 0:
        e = math.exp(-z)
        return 1.0 / (1.0 + e)
    e = math.exp(z)
    return e / (1.0 + e)


def _as_float(value) -> float | None:
    if value is None or value == "":
        return None
    try:
        return float(value)
    except (TypeError, ValueError):
        return None


class SeverityModel:
    """Loads the artifact once and scores payloads in microseconds."""

    def __init__(self) -> None:
        self._lock = threading.RLock()
        self._artifact: dict | None = None
        self._path: Path | None = None
        self._checksum: str | None = None
        self._error: str | None = None

    # -- lifecycle ---------------------------------------------------------
    def load(self, path: str | Path) -> bool:
        target = Path(path)
        if not target.is_absolute():
            target = (BASE_DIR / target).resolve()
        with self._lock:
            try:
                raw = target.read_bytes()
                artifact = json.loads(raw.decode("utf-8"))
            except (OSError, ValueError) as exc:
                self._artifact = None
                self._path = target
                self._checksum = None
                self._error = f"{type(exc).__name__}: cannot read {target.name}"
                return False

            if artifact.get("schema") != ARTIFACT_SCHEMA:
                self._artifact = None
                self._error = f"unsupported artifact schema {artifact.get('schema')!r}"
                return False
            if not isinstance(artifact.get("terms"), list) or "intercept" not in artifact:
                self._artifact = None
                self._error = "artifact is missing 'intercept' or 'terms'"
                return False

            self._artifact = artifact
            self._path = target
            self._checksum = hashlib.sha256(raw).hexdigest()
            self._error = None
            return True

    def reload(self) -> bool:
        if self._path is None:
            return False
        return self.load(self._path)

    @property
    def is_loaded(self) -> bool:
        return self._artifact is not None

    @property
    def version(self) -> str:
        if not self._artifact:
            return "none"
        return str(self._artifact.get("version", "unknown"))

    def status(self) -> dict:
        return {
            "loaded": self.is_loaded,
            "version": self.version,
            "artifact": self._path.name if self._path else None,
            "checksum": self._checksum,
            "error": self._error,
        }

    def artifact_meta(self) -> dict:
        if not self._artifact:
            return {}
        return {
            "version": self.version,
            "algorithm": self._artifact.get("algorithm"),
            "trained_at": self._artifact.get("trained_at"),
            "threshold": self._artifact.get("threshold"),
            "years": self._artifact.get("years", {}),
            "metrics": self._artifact.get("metrics", {}),
            "feature_count": len(self._artifact.get("terms", [])),
            "checksum": self._checksum,
        }

    # -- inference ---------------------------------------------------------
    def _term_value(self, term: dict, payload: dict) -> tuple[float, str | None]:
        feature = term["feature"]
        kind = term.get("kind", "categorical")
        raw = payload.get(feature)
        missing = float(term.get("missing_weight", 0.0))

        if kind == "cyclic":
            value = _as_float(raw)
            if value is None:
                return missing, None
            period = float(term.get("period", 24))
            angle = 2.0 * math.pi * value / period
            contribution = float(term.get("w_sin", 0.0)) * math.sin(angle) + float(
                term.get("w_cos", 0.0)
            ) * math.cos(angle)
            return contribution, f"{feature}={int(value) if value == int(value) else value}"

        if kind == "numeric":
            value = _as_float(raw)
            if value is None:
                return missing, None
            center = float(term.get("center", 0.0))
            scale = float(term.get("scale", 1.0)) or 1.0
            contribution = ((value - center) / scale) * float(term.get("weight", 0.0))
            return contribution, f"{feature}={value:g}"

        # categorical
        if raw is None or raw == "":
            return float(term.get("missing_weight", term.get("else_weight", 0.0))), None
        label_value = term.get("value")
        matches = str(raw) == str(label_value)
        weight = float(term.get("weight", 0.0)) if matches else float(term.get("else_weight", 0.0))
        return weight, f"{feature}={raw}" if matches else None

    def score(self, payload: dict) -> dict:
        """Return probability, 0-100 score, band and the factor breakdown."""
        if not self._artifact:
            raise RuntimeError("model artifact is not loaded")

        z = float(self._artifact.get("intercept", 0.0))
        factors: list[dict] = []
        for term in self._artifact["terms"]:
            contribution, label = self._term_value(term, payload)
            z += contribution
            if label and abs(contribution) >= 0.005:
                factors.append(
                    {
                        "feature": label,
                        "contribution": round(contribution, 4),
                        "direction": "up" if contribution >= 0 else "down",
                    }
                )

        calibration = self._artifact.get("calibration") or {}
        if calibration:
            z = z * float(calibration.get("a", 1.0)) + float(calibration.get("b", 0.0))

        probability = _sigmoid(z)
        score = round(probability * 100.0, 1)
        factors.sort(key=lambda item: abs(item["contribution"]), reverse=True)
        return {
            "ksi_probability": round(probability, 4),
            "risk_score": score,
            "risk_band": risk_band(score),
            "threshold": float(self._artifact.get("threshold", 0.5)),
            "model_version": self.version,
            "source": "model",
            "factors": factors[:4],
        }

    # -- documented fallback (no artifact) ---------------------------------
    @staticmethod
    def fallback_score(payload: dict) -> dict:
        """Coarse rules copied from the EDA, clearly labelled `fallback`."""
        score = 18.0
        reasons: list[dict] = []

        def bump(points: float, label: str) -> None:
            nonlocal score
            score += points
            reasons.append(
                {
                    "feature": label,
                    "contribution": round(points / 100.0, 4),
                    "direction": "up" if points >= 0 else "down",
                }
            )

        if payload.get("weather_conditions") in {"rain", "snow", "fog"}:
            bump(9.0, f"weather_conditions={payload['weather_conditions']}")
        if payload.get("light_conditions") in {"dark_lit", "dark_unlit", "dark_unknown"}:
            bump(11.0, f"light_conditions={payload['light_conditions']}")
        if payload.get("road_surface_conditions") in {"wet", "snow", "flood"}:
            bump(6.0, f"road_surface_conditions={payload['road_surface_conditions']}")
        if payload.get("road_type") == "single_carriageway":
            bump(4.0, "road_type=single_carriageway")
        if payload.get("junction_detail") in {"t_junction", "crossroads", "roundabout"}:
            bump(5.0, f"junction_detail={payload['junction_detail']}")
        speed = _as_float(payload.get("speed_limit"))
        if speed is not None and speed >= 50:
            bump(10.0 if speed >= 60 else 7.0, f"speed_limit={int(speed)}")
        mode = payload.get("transport_mode")
        if mode in {"motorcycle", "bicycle", "walking"}:
            bump(8.0, f"transport_mode={mode}")
        hour = _as_float(payload.get("hour"))
        if hour is not None and (hour >= 22 or hour <= 4):
            bump(6.0, f"hour={int(hour)}")

        score = max(1.0, min(97.0, score))
        return {
            "ksi_probability": round(score / 100.0, 4),
            "risk_score": round(score, 1),
            "risk_band": risk_band(score),
            "threshold": 0.5,
            "model_version": "fallback-v1",
            "source": "fallback",
            "factors": reasons[:4],
        }


MODEL = SeverityModel()


def load_model_from_config(app) -> bool:
    """Boot-time load: explicit artifact first, then the active registry row."""
    artifact_name = app.config.get("MODEL_ARTIFACT")
    model_dir = app.config.get("MODEL_DIR", "models")
    candidate = Path(model_dir) / artifact_name if artifact_name else None
    if candidate is not None and (BASE_DIR / candidate).exists():
        return MODEL.load(candidate)

    try:
        from app.modules.admin.models import ModelVersion

        active = ModelVersion.query.filter_by(is_active=True).first()
        if active and active.artifact_path:
            return MODEL.load(active.artifact_path)
    except Exception:  # pragma: no cover - DB not migrated yet on first boot
        return False
    return False
