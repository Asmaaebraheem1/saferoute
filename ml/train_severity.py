"""Train the KSI severity model and export the runtime artifact.

Pipeline
  1. fit    : 2021-2023 (logistic regression on a one-hot + cyclic design)
  2. calib  : 2024 (Platt scaling, threshold tuned for recall)
  3. test   : 2025 (reported, never used for fitting)
  4. export : backend/models/severity_ksi.json (linear terms) + metadata.json

Why logistic regression is served: it is a linear scorecard, so the backend can
score in pure Python with no numpy/sklearn at runtime, and every contribution is
explainable. Tree models are fitted only to benchmark the bar they must beat;
their scores go into metadata.json, not into the artifact.

Usage (from the repository root):
  python ml/train_severity.py --demo
  python ml/train_severity.py --collisions data/dft-dft-road-collisions-safety-data-2021.csv
"""

from __future__ import annotations

import argparse
import hashlib
import json
import sys
import time
from datetime import datetime, timezone
from pathlib import Path

import numpy as np
import pandas as pd
from sklearn.ensemble import RandomForestClassifier
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import (
    average_precision_score,
    brier_score_loss,
    confusion_matrix,
    f1_score,
    precision_score,
    recall_score,
    roc_auc_score,
)

sys.path.insert(0, str(Path(__file__).resolve().parent))

from dataset import TARGET, make_demo_frame, prepare  # noqa: E402
from features import DesignEncoder, load_spec, split_years  # noqa: E402

ARTIFACT_SCHEMA = "saferoute.severity.v1"
REPO_ROOT = Path(__file__).resolve().parents[1]
DEFAULT_OUT = REPO_ROOT / "backend" / "models" / "severity_ksi.json"
DEFAULT_METADATA = REPO_ROOT / "backend" / "models" / "metadata.json"


def _metrics(y_true: np.ndarray, probabilities: np.ndarray, threshold: float) -> dict:
    labels = (probabilities >= threshold).astype(int)
    tn, fp, fn, tp = confusion_matrix(y_true, labels, labels=[0, 1]).ravel()
    balanced = 0.5 * (tp / (tp + fn) if tp + fn else 0.0) + 0.5 * (tn / (tn + fp) if tn + fp else 0.0)
    return {
        "n": int(len(y_true)),
        "base_rate": round(float(np.mean(y_true)), 4),
        "threshold": round(float(threshold), 4),
        "accuracy": round(float((tp + tn) / len(y_true)), 4),
        "balanced_accuracy": round(float(balanced), 4),
        # what a model that always answers "not serious" would score - the bar to beat
        "all_negative_accuracy": round(float(1 - np.mean(y_true)), 4),
        "recall": round(float(recall_score(y_true, labels, zero_division=0)), 4),
        "precision": round(float(precision_score(y_true, labels, zero_division=0)), 4),
        "f1": round(float(f1_score(y_true, labels, zero_division=0)), 4),
        "roc_auc": round(float(roc_auc_score(y_true, probabilities)), 4) if len(set(y_true)) > 1 else None,
        "pr_auc": round(float(average_precision_score(y_true, probabilities)), 4) if len(set(y_true)) > 1 else None,
        "brier": round(float(brier_score_loss(y_true, probabilities)), 4),
        "confusion": {"tn": int(tn), "fp": int(fp), "fn": int(fn), "tp": int(tp)},
    }


def _accuracy_curve(y_true: np.ndarray, probabilities: np.ndarray, steps: int = 99) -> dict:
    """The best accuracy this model can reach, and what it costs in recall."""
    best = {"threshold": 0.5, "accuracy": -1.0, "recall": 0.0, "precision": 0.0}
    for threshold in np.arange(0.01, 1.0, 1.0 / steps):
        labels = (probabilities >= threshold).astype(int)
        accuracy = float((labels == y_true).mean())
        if accuracy > best["accuracy"]:
            tp = int(((labels == 1) & (y_true == 1)).sum())
            fp = int(((labels == 1) & (y_true == 0)).sum())
            fn = int(((labels == 0) & (y_true == 1)).sum())
            denom_r, denom_p = tp + fn, tp + fp
            best = {
                "threshold": round(float(threshold), 3),
                "accuracy": round(accuracy, 4),
                "recall": round(tp / denom_r, 4) if denom_r else 0.0,
                "precision": round(tp / denom_p, 4) if denom_p else 0.0,
            }
    return best


def _best_threshold(
    y_true: np.ndarray, probabilities: np.ndarray, target_recall: float = 0.80
) -> float:
    """Highest threshold that still flags `target_recall` of the serious injuries.

    Recall-first is the right trade for a safety product, but "flag everything" is
    useless, so instead of maximising F-beta we pin recall on the calibration year
    and take the threshold that gives the best precision at that recall.
    """
    best = 0.05
    for threshold in np.round(np.arange(0.95, 0.04, -0.01), 2):
        labels = (probabilities >= threshold).astype(int)
        tp = int(((labels == 1) & (y_true == 1)).sum())
        fn = int(((labels == 0) & (y_true == 1)).sum())
        recall = tp / (tp + fn) if tp + fn else 0.0
        if recall >= target_recall:
            best = float(threshold)
            break
    return best


def _fit_platt(logits: np.ndarray, y_true: np.ndarray) -> tuple[float, float]:
    calibration = LogisticRegression(solver="lbfgs", C=1e6)
    calibration.fit(logits.reshape(-1, 1), y_true)
    return float(calibration.coef_[0][0]), float(calibration.intercept_[0])


def _benchmarks(encoder: DesignEncoder, fit: pd.DataFrame, test: pd.DataFrame, seed: int) -> dict:
    results: dict[str, dict] = {}
    x_fit = encoder.transform(fit)
    x_test = encoder.transform(test)
    y_fit, y_test = fit[TARGET].to_numpy(), test[TARGET].to_numpy()

    forest = RandomForestClassifier(
        n_estimators=200, max_depth=12, min_samples_leaf=20, class_weight="balanced", n_jobs=-1, random_state=seed
    )
    forest.fit(x_fit, y_fit)
    forest_probability = forest.predict_proba(x_test)[:, 1]
    results["random_forest"] = {
        "pr_auc": round(float(average_precision_score(y_test, forest_probability)), 4),
        "roc_auc": round(float(roc_auc_score(y_test, forest_probability)), 4),
        "note": "benchmark only - not exported to the runtime artifact",
    }

    try:
        import lightgbm as lgb

        booster = lgb.LGBMClassifier(
            n_estimators=300,
            learning_rate=0.05,
            num_leaves=31,
            class_weight="balanced",
            random_state=seed,
        )
        booster.fit(x_fit, y_fit)
        probability = booster.predict_proba(x_test)[:, 1]
        results["lightgbm"] = {
            "pr_auc": round(float(average_precision_score(y_test, probability)), 4),
            "roc_auc": round(float(roc_auc_score(y_test, probability)), 4),
            "note": "benchmark only - not exported to the runtime artifact",
        }
    except ImportError:
        results["lightgbm"] = {"skipped": "lightgbm is not installed (optional)"}
    return results


def train(frame: pd.DataFrame, test_year: int, seed: int, version: str | None, benchmarks: bool = True,
          demo: bool = False, target_recall: float = 0.80) -> tuple[dict, dict]:
    spec = load_spec()
    fit, calib, test = split_years(frame, test_year)
    if fit.empty or calib.empty or test.empty:
        raise SystemExit("not enough rows per split - use --demo or pass more CSVs")

    encoder = DesignEncoder(spec).fit(fit)
    x_fit, x_calib, x_test = encoder.transform(fit), encoder.transform(calib), encoder.transform(test)
    y_fit = fit[TARGET].to_numpy()
    y_calib = calib[TARGET].to_numpy()
    y_test = test[TARGET].to_numpy()

    model = LogisticRegression(max_iter=2000, C=1.0, class_weight="balanced", solver="lbfgs")
    model.fit(x_fit, y_fit)

    a, b = _fit_platt(model.decision_function(x_calib), y_calib)
    calibrated = 1 / (1 + np.exp(-(a * model.decision_function(x_calib) + b)))
    threshold = _best_threshold(y_calib, calibrated, target_recall)

    test_probability = 1 / (1 + np.exp(-(a * model.decision_function(x_test) + b)))
    metrics = _metrics(y_test, test_probability, threshold)
    calibration_metrics = _metrics(y_calib, calibrated, threshold)

    version = version or datetime.now(timezone.utc).strftime("%Y.%m.%d")
    years = sorted(int(year) for year in frame["year"].dropna().unique())
    artifact = {
        "schema": ARTIFACT_SCHEMA,
        "version": version,
        "algorithm": "logistic_regression",
        "target": TARGET,
        "trained_at": datetime.now(timezone.utc).isoformat(),
        "intercept": round(float(model.intercept_[0]), 6),
        "calibration": {"method": "platt", "a": round(a, 6), "b": round(b, 6)},
        "threshold": round(float(threshold), 4),
        "years": {
            "fit": sorted(int(year) for year in fit["year"].unique()),
            "calibration": sorted(int(year) for year in calib["year"].unique()),
            "test": sorted(int(year) for year in test["year"].unique()),
        },
        "terms": encoder.terms(model.coef_[0]),
        "metrics": metrics,
        "demo": bool(demo),
        "notes": (
            "Linear scorecard. Score with sigmoid(a*(intercept+sum(terms)) + b). "
            "Predicts the probability that an injury would be serious or fatal if a collision "
            "happened in these conditions - never that a collision will happen."
        ),
    }

    metadata = {
        "schema": "saferoute.metadata.v1",
        "demo": bool(demo),
        "version": version,
        "trained_at": artifact["trained_at"],
        "rows": {"total": int(len(frame)), "fit": int(len(fit)), "calibration": int(len(calib)), "test": int(len(test))},
        "years": artifact["years"],
        "all_years": years,
        "ksi_rate": round(float(frame[TARGET].mean()), 4),
        "metrics": {"test": metrics, "calibration": calibration_metrics,
                    "accuracy_ceiling": _accuracy_curve(y_test, test_probability),
                    "target_recall": target_recall},
        "comparison": _benchmarks(encoder, fit, test, seed) if benchmarks else {"skipped": "disabled"},
        "features": {
            "inputs": [item["name"] for item in spec["inputs"]],
            "terms": len(artifact["terms"]),
            "excluded_leakage": spec["excluded_leakage"],
        },
        "environment": {
            "python": sys.version.split()[0],
            "pandas": pd.__version__,
            "numpy": np.__version__,
        },
    }
    return artifact, metadata


def main() -> None:
    parser = argparse.ArgumentParser(description="Train and export the SafeRoute severity model")
    parser.add_argument("--collisions", help="STATS19 collision CSV (file, list or glob; omit with --demo)")
    parser.add_argument("--vehicles", help="STATS19 vehicle CSV (mode + driver age band, collision-level frames)")
    parser.add_argument("--casualties", help="STATS19 casualty CSV (one row per casualty; recommended)")
    parser.add_argument("--demo", action="store_true", help="synthesise a demo dataset")
    parser.add_argument("--demo-rows", type=int, default=60000)
    parser.add_argument("--test-year", type=int, default=None, help="default: last year in the data")
    parser.add_argument("--seed", type=int, default=20261203)
    parser.add_argument("--version", default=None, help="artifact version, e.g. 2026.12.1")
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT)
    parser.add_argument("--metadata", type=Path, default=DEFAULT_METADATA)
    parser.add_argument("--skip-benchmarks", action="store_true")
    parser.add_argument("--target-recall", type=float, default=0.80,
                        help="pin recall at this level when picking the threshold (default 0.80)")
    args = parser.parse_args()

    if not args.collisions and not args.demo:
        parser.error("pass --demo or --collisions <csv>")

    started = time.time()
    if args.demo:
        frame = make_demo_frame(rows=args.demo_rows, seed=args.seed)
        source = f"demo:{args.demo_rows} rows, seed {args.seed}"
    else:
        frame = prepare(args.collisions, args.demo_rows, args.seed, args.vehicles, args.casualties)
        names = [Path(piece).name for piece in str(args.collisions).replace(",", " ").split()]
        if args.casualties:
            names += [Path(piece).name for piece in str(args.casualties).replace(",", " ").split()]
        source = " + ".join(names)

    digest = hashlib.sha256(pd.util.hash_pandas_object(frame, index=True).values.tobytes()).hexdigest()
    test_year = args.test_year or int(frame["year"].max())
    artifact, metadata = train(
        frame, test_year, args.seed, args.version,
        benchmarks=not args.skip_benchmarks, demo=bool(args.demo), target_recall=args.target_recall,
    )
    metadata["dataset"] = {"source": source, "sha256": digest, "seconds": round(time.time() - started, 2)}

    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(json.dumps(artifact, indent=2) + "\n", encoding="utf-8")
    args.metadata.write_text(json.dumps(metadata, indent=2) + "\n", encoding="utf-8")

    metrics = artifact["metrics"]
    ceiling = metadata["metrics"]["accuracy_ceiling"]
    print(f"artifact : {args.out}")
    print(f"metadata : {args.metadata}")
    print(f"version  : {artifact['version']}   terms: {len(artifact['terms'])}   threshold: {artifact['threshold']}")
    print(f"test     : recall {metrics['recall']:.3f}  precision {metrics['precision']:.3f} "
          f"accuracy {metrics['accuracy']:.3f}  pr_auc {metrics['pr_auc']}  brier {metrics['brier']}  n {metrics['n']}")
    print(f"baseline : always-not-serious accuracy {metrics['all_negative_accuracy']:.3f} "
          f"(KSI rate {metrics['base_rate']:.3f})")
    print(f"ceiling  : best accuracy {ceiling['accuracy']:.3f} at threshold {ceiling['threshold']} "
          f"- but recall drops to {ceiling['recall']:.3f}")
    print("next     : python -m flask --app run.py model-reload")


if __name__ == "__main__":
    main()
