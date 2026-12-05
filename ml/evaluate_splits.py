"""Compare train/test splits for the KSI model and report every metric.

Answers two questions with numbers instead of opinion:
  * 70/30 vs 80/20 - which split gives the better test score?
  * what is the highest *accuracy* this feature set can reach at all?

Usage (from the repository root):
  python ml/evaluate_splits.py
  python ml/evaluate_splits.py --frame data/frame.pkl
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

import numpy as np
import pandas as pd
from sklearn.ensemble import RandomForestClassifier
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import (
    accuracy_score,
    average_precision_score,
    balanced_accuracy_score,
    confusion_matrix,
    f1_score,
    precision_score,
    recall_score,
    roc_auc_score,
)
from sklearn.model_selection import train_test_split

REPO_ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(REPO_ROOT / "ml"))

from dataset import TARGET, load_stats19  # noqa: E402
from features import DesignEncoder, load_spec  # noqa: E402


def get_frame(args) -> pd.DataFrame:
    cache = Path(args.frame)
    if cache.exists():
        print(f"loading cached frame {cache}")
        return pd.read_pickle(cache)
    frame = load_stats19(args.collisions, vehicle_csv=args.vehicles, casualty_csv=args.casualties)
    cache.parent.mkdir(parents=True, exist_ok=True)
    frame.to_pickle(cache)
    return frame


def score(y_true, probability, threshold) -> dict:
    labels = (probability >= threshold).astype(int)
    tn, fp, fn, tp = confusion_matrix(y_true, labels, labels=[0, 1]).ravel()
    return {
        "accuracy": round(float(accuracy_score(y_true, labels)), 4),
        "balanced_accuracy": round(float(balanced_accuracy_score(y_true, labels)), 4),
        "precision": round(float(precision_score(y_true, labels, zero_division=0)), 4),
        "recall": round(float(recall_score(y_true, labels, zero_division=0)), 4),
        "f1": round(float(f1_score(y_true, labels, zero_division=0)), 4),
        "roc_auc": round(float(roc_auc_score(y_true, probability)), 4),
        "pr_auc": round(float(average_precision_score(y_true, probability)), 4),
        "tn": int(tn), "fp": int(fp), "fn": int(fn), "tp": int(tp),
        "n": int(len(y_true)),
    }


def best_accuracy_threshold(y_true, probability) -> tuple[float, dict]:
    """The single best achievable *accuracy* and the threshold that reaches it."""
    best = (0.0, -1.0)
    for threshold in np.round(np.arange(0.01, 1.0, 0.01), 2):
        result = score(y_true, probability, float(threshold))
        if result["accuracy"] > best[1]:
            best = (float(threshold), result["accuracy"])
    return best[0], score(y_true, probability, best[0])


def recall_first_threshold(y_true, probability, target_recall: float = 0.80) -> float:
    for threshold in np.round(np.arange(0.95, 0.04, -0.01), 2):
        labels = (probability >= threshold).astype(int)
        tp = int(((labels == 1) & (y_true == 1)).sum())
        fn = int(((labels == 0) & (y_true == 1)).sum())
        if tp + fn and tp / (tp + fn) >= target_recall:
            return float(threshold)
    return 0.05


def run(frame: pd.DataFrame, ratios: list[float], random_state: int) -> list[dict]:
    spec = load_spec()
    rows: list[dict] = []
    y_all = frame[TARGET].to_numpy()
    years = frame["year"].to_numpy()

    for ratio in ratios:
        # ---- (a) random stratified split -------------------------------------
        fit_idx, test_idx = train_test_split(
            np.arange(len(frame)), train_size=ratio, random_state=random_state, stratify=y_all
        )
        encoder = DesignEncoder(spec).fit(frame.iloc[fit_idx])
        x_fit, x_test = encoder.transform(frame.iloc[fit_idx]), encoder.transform(frame.iloc[test_idx])
        y_fit, y_test = y_all[fit_idx], y_all[test_idx]

        model = LogisticRegression(max_iter=2000, C=1.0, class_weight="balanced", solver="lbfgs")
        model.fit(x_fit, y_fit)
        probability = model.predict_proba(x_test)[:, 1]

        thr_rf = recall_first_threshold(y_test, probability)
        thr_acc, at_acc = best_accuracy_threshold(y_test, probability)
        rows.append({
            "split": f"random {int(ratio * 100)}/{int(round((1 - ratio) * 100))}",
            "n_fit": len(y_fit), "n_test": len(y_test),
            "test_positive_rate": round(float(y_test.mean()), 4),
            "all_negative_accuracy": round(float(1 - y_test.mean()), 4),
            "threshold": round(thr_rf, 2), **{k: v for k, v in score(y_test, probability, thr_rf).items() if k in
                                              ("accuracy", "balanced_accuracy", "precision", "recall", "f1", "roc_auc", "pr_auc")},
            "best_acc_threshold": round(thr_acc, 2),
            "best_accuracy": at_acc["accuracy"],
            "best_accuracy_recall": at_acc["recall"],
            "best_accuracy_precision": at_acc["precision"],
        })

        # ---- (b) time-ordered split, same proportions -------------------------
        order = np.argsort(years, kind="stable")
        cut = int(len(order) * ratio)
        fit_t, test_t = order[:cut], order[cut:]
        encoder_t = DesignEncoder(spec).fit(frame.iloc[fit_t])
        model_t = LogisticRegression(max_iter=2000, C=1.0, class_weight="balanced", solver="lbfgs")
        model_t.fit(encoder_t.transform(frame.iloc[fit_t]), y_all[fit_t])
        prob_t = model_t.predict_proba(encoder_t.transform(frame.iloc[test_t]))[:, 1]
        thr_t = recall_first_threshold(y_all[test_t], prob_t)
        thr_at, at_at = best_accuracy_threshold(y_all[test_t], prob_t)
        rows.append({
            "split": f"time {int(ratio * 100)}/{int(round((1 - ratio) * 100))}",
            "n_fit": len(fit_t), "n_test": len(test_t),
            "test_positive_rate": round(float(y_all[test_t].mean()), 4),
            "all_negative_accuracy": round(float(1 - y_all[test_t].mean()), 4),
            "threshold": round(thr_t, 2),
            **{k: v for k, v in score(y_all[test_t], prob_t, thr_t).items() if k in
               ("accuracy", "balanced_accuracy", "precision", "recall", "f1", "roc_auc", "pr_auc")},
            "best_acc_threshold": round(thr_at, 2),
            "best_accuracy": at_at["accuracy"],
            "best_accuracy_recall": at_at["recall"],
            "best_accuracy_precision": at_at["precision"],
        })

        # ---- (c) the strongest model available, for the ceiling --------------
        forest = RandomForestClassifier(
            n_estimators=300, max_depth=16, min_samples_leaf=10, class_weight="balanced",
            n_jobs=-1, random_state=random_state,
        )
        forest.fit(x_fit, y_fit)
        prob_f = forest.predict_proba(x_test)[:, 1]
        thr_f, at_f = best_accuracy_threshold(y_test, prob_f)
        rows.append({
            "split": f"random {int(ratio * 100)}/{int(round((1 - ratio) * 100))} + forest",
            "n_fit": len(y_fit), "n_test": len(y_test),
            "test_positive_rate": round(float(y_test.mean()), 4),
            "all_negative_accuracy": round(float(1 - y_test.mean()), 4),
            "threshold": round(thr_f, 2),
            "accuracy": at_f["accuracy"], "balanced_accuracy": at_f["balanced_accuracy"],
            "precision": at_f["precision"], "recall": at_f["recall"], "f1": at_f["f1"],
            "roc_auc": round(float(roc_auc_score(y_test, prob_f)), 4),
            "pr_auc": round(float(average_precision_score(y_test, prob_f)), 4),
            "best_acc_threshold": round(thr_f, 2),
            "best_accuracy": at_f["accuracy"],
            "best_accuracy_recall": at_f["recall"],
            "best_accuracy_precision": at_f["precision"],
        })
    return rows


def main() -> None:
    parser = argparse.ArgumentParser(description="Compare train/test splits")
    parser.add_argument("--collisions")
    parser.add_argument("--vehicles")
    parser.add_argument("--casualties")
    parser.add_argument("--frame", default=str(REPO_ROOT / "data" / "frame.pkl"))
    parser.add_argument("--ratios", type=float, nargs="*", default=[0.7, 0.8])
    parser.add_argument("--seed", type=int, default=20261203)
    args = parser.parse_args()

    frame = get_frame(args)
    print(f"frame: {len(frame):,} rows, {int(frame[TARGET].sum()):,} KSI "
          f"({frame[TARGET].mean():.1%}), years {int(frame['year'].min())}-{int(frame['year'].max())}")

    rows = run(frame, args.ratios, args.seed)
    table = pd.DataFrame(rows)
    columns = ["split", "n_fit", "n_test", "test_positive_rate", "all_negative_accuracy", "threshold",
               "accuracy", "balanced_accuracy", "precision", "recall", "f1", "roc_auc", "pr_auc",
               "best_acc_threshold", "best_accuracy"]
    print()
    print(table[columns].to_string(index=False))
    print()
    out = REPO_ROOT / "data" / "split_results.csv"
    table.to_csv(out, index=False)
    print(f"written: {out}")


if __name__ == "__main__":
    main()
