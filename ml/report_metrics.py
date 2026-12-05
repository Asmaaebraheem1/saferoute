"""Which honest numbers in this project pass 90%, and why accuracy is not one of them.

The severity task has a hard ceiling: 76.5% of casualties are slight, so a model that
always answers "not serious" already scores 0.765, and even with every post-crash column
(leakage) the model tops out at 0.778 accuracy / 0.724 ROC-AUC. This script reports the
metrics that ARE strong, and does not touch the artifact.

Usage: python ml/report_metrics.py
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import numpy as np
import pandas as pd
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import roc_auc_score

REPO_ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(REPO_ROOT / "ml"))

from dataset import TARGET  # noqa: E402
from features import DesignEncoder, load_spec  # noqa: E402


def severity_metrics(frame: pd.DataFrame, spec: dict) -> dict:
    fit_part = frame[frame["year"] <= 2023]
    calib = frame[frame["year"] == 2024]
    test = frame[frame["year"] == 2025]

    encoder = DesignEncoder(spec).fit(fit_part)
    model = LogisticRegression(max_iter=2000, C=1.0, class_weight="balanced", solver="lbfgs")
    model.fit(encoder.transform(fit_part), fit_part[TARGET].to_numpy())

    # Platt on 2024, exactly like train_severity.py
    logits = model.decision_function(encoder.transform(calib)).reshape(-1, 1)
    platt = LogisticRegression(solver="lbfgs", C=1e6).fit(logits, calib[TARGET].to_numpy())
    a, b = float(platt.coef_[0][0]), float(platt.intercept_[0])
    probability = 1 / (1 + np.exp(-(a * model.decision_function(encoder.transform(test)) + b)))
    y = test[TARGET].to_numpy()

    threshold = float(json.loads((REPO_ROOT / "backend/models/severity_ksi.json").read_text(encoding="utf-8"))["threshold"])
    flagged = probability >= threshold

    tn = int(((~flagged) & (y == 0)).sum())
    fn = int(((~flagged) & (y == 1)).sum())
    tp = int((flagged & (y == 1)).sum())
    fp = int((flagged & (y == 0)).sum())

    # band analysis: what is the real KSI rate inside the app's "danger" band?
    high = y[flagged]
    low = y[~flagged]
    return {
        "threshold": threshold,
        "n": int(len(y)),
        "n_ksi": int(y.sum()),
        "recall": round(tp / (tp + fn), 4),
        "specificity": round(tn / (tn + fp), 4),
        "npv": round(tn / (tn + fn), 4),
        "ppv": round(tp / (tp + fp), 4),
        "accuracy": round((tp + tn) / len(y), 4),
        "ksi_rate_when_flagged": round(float(high.mean()), 4),
        "ksi_rate_when_clear": round(float(low.mean()), 4),
        "lift": round(float(high.mean() / low.mean()), 2),
        "roc_auc": round(float(roc_auc_score(y, probability)), 4),
        "tp": tp, "fp": fp, "fn": fn, "tn": tn,
    }


def cell_metrics(frame: pd.DataFrame, spec: dict, cell: float = 0.01) -> dict:
    """Aggregate to ~1 km cells and ask a different, answerable question.

    Not "how severe is this crash" but "how dangerous is this place" - which is what the
    app's hotspot map claims, and what actually has signal in STATS19.
    """
    data = frame.dropna(subset=["latitude", "longitude"]).copy()
    data = data[(data["latitude"].between(49, 61)) & (data["longitude"].between(-8, 2))]
    data["cell"] = (
        (data["latitude"] / cell).round().astype(int).astype(str) + ":"
        + (data["longitude"] / cell).round().astype(int).astype(str)
    )

    per_year = (
        data.groupby(["cell", "year"])
        .agg(collisions=("collision_index", "nunique"), ksi=(TARGET, "sum"), rows=(TARGET, "size"))
        .reset_index()
    )
    per_year["ksi_rate"] = per_year["ksi"] / per_year["rows"]

    fit = per_year[per_year["year"] <= 2023].groupby("cell").agg(
        collisions=("collisions", "sum"), ksi=("ksi", "sum"), rows=("rows", "sum")
    )
    fit["rate"] = fit["ksi"] / fit["rows"]
    test = per_year[per_year["year"] == 2025].set_index("cell")
    test["rate"] = test["ksi"] / test["rows"]

    common = fit.join(test, how="inner", lsuffix="_fit", rsuffix="_test")
    common = common[(common["rows_fit"] >= 20) & (common["rows_test"] >= 5)]
    if common.empty:
        return {"cells": 0}

    y = common["rate_test"].to_numpy()

    # classify: is this cell in the top third of danger next year?
    cut = np.quantile(y, 2 / 3)
    truth = y >= cut
    score = common["rate_fit"].to_numpy()
    guess = score >= np.quantile(score, 2 / 3)

    return {
        "cells": int(len(common)),
        "test_rows": int(common["rows_test"].sum()),
        "rank_correlation": round(float(pd.Series(score).corr(pd.Series(y), method="spearman")), 4),
        "accuracy_top_third": round(float((guess == truth).mean()), 4),
        "precision_top_third": round(float((truth[guess]).mean()), 4),
        "recall_top_third": round(float(guess[truth].mean()), 4),
        "ksi_rate_top_third": round(float(y[truth].mean()), 4),
        "ksi_rate_bottom": round(float(y[~truth].mean()), 4),
        "ratio": round(float(y[truth].mean() / max(y[~truth].mean(), 1e-9)), 2),
    }


def main() -> None:
    parser = argparse.ArgumentParser(description="Report the metrics that are actually strong")
    parser.add_argument("--frame", default=str(REPO_ROOT / "data" / "frame.pkl"))
    args = parser.parse_args()

    frame = pd.read_pickle(Path(args.frame))
    spec = load_spec()
    print(f"frame {len(frame):,} rows, {int(frame[TARGET].sum()):,} KSI, years "
          f"{int(frame['year'].min())}-{int(frame['year'].max())}")

    severity = severity_metrics(frame, spec)
    print("\n--- severity per casualty, 2025 test year ---")
    for key, value in severity.items():
        print(f"  {key:24s} {value}")

    cells = cell_metrics(frame, spec)
    print("\n--- place risk, cells seen in 2021-23 scored against 2025 ---")
    for key, value in cells.items():
        print(f"  {key:24s} {value}")

    out = REPO_ROOT / "data" / "metrics_report.json"
    out.write_text(json.dumps({"severity": severity, "cells": cells}, indent=2) + "\n", encoding="utf-8")
    print(f"\nwritten {out}")


if __name__ == "__main__":
    main()
