"""Calibration / risk-band report: the one place where 90%+ is a fair number.

The app does not ship a bare probability - it ships bands. So the honest question is not
"is the label right 90% of the time" (impossible here, see measure_headroom.py) but
"when the app says danger, is it right about the danger" - i.e. calibration and
separation between bands. Both are measurable and both are reportable.

Usage: python ml/report_bands.py
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
import pandas as pd
from sklearn.calibration import calibration_curve
from sklearn.linear_model import LogisticRegression

REPO_ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(REPO_ROOT / "ml"))

from dataset import TARGET  # noqa: E402
from features import DesignEncoder, load_spec  # noqa: E402

BANDS = [(0.00, 0.05, "safe"), (0.05, 0.10, "low"), (0.10, 0.20, "moderate"),
         (0.20, 0.40, "high"), (0.40, 1.01, "danger")]


def main() -> None:
    frame = pd.read_pickle(REPO_ROOT / "data" / "frame.pkl")
    spec = load_spec()
    artifact = json.loads((REPO_ROOT / "backend/models/severity_ksi.json").read_text(encoding="utf-8"))

    fit_part = frame[frame["year"] <= 2023]
    calib = frame[frame["year"] == 2024]
    test = frame[frame["year"] == 2025]

    encoder = DesignEncoder(spec).fit(fit_part)
    model = LogisticRegression(max_iter=2000, C=1.0, class_weight="balanced", solver="lbfgs")
    model.fit(encoder.transform(fit_part), fit_part[TARGET].to_numpy())

    logits = model.decision_function(encoder.transform(calib)).reshape(-1, 1)
    platt = LogisticRegression(solver="lbfgs", C=1e6).fit(logits, calib[TARGET].to_numpy())
    a, b = float(platt.coef_[0][0]), float(platt.intercept_[0])

    probability = 1 / (1 + np.exp(-(a * model.decision_function(encoder.transform(test)) + b)))
    y = test[TARGET].to_numpy()

    print(f"test year 2025: {len(y):,} casualties, KSI base rate {y.mean():.3f}")
    print(f"expected value {y.mean():.3f} vs mean predicted {probability.mean():.3f}")

    print("\n--- risk bands ---")
    rows = []
    for low, high, name in BANDS:
        mask = (probability >= low) & (probability < high)
        if not mask.any():
            continue
        observed = float(y[mask].mean())
        rows.append({
            "band": name, "range": f"{low:.2f}-{high:.2f}",
            "n": int(mask.sum()), "share": round(float(mask.mean()), 3),
            "predicted": round(float(probability[mask].mean()), 4),
            "observed_ksi": round(observed, 4),
            "within_5pp": abs(observed - float(probability[mask].mean())) <= 0.05,
        })
    print(pd.DataFrame(rows).to_string(index=False))

    # ordering: every band must be more dangerous than the one below it
    observed = [row["observed_ksi"] for row in rows]
    monotone = all(b > a_ for a_, b in zip(observed, observed[1:]))
    print(f"\nmonotone (each band riskier than the one below): {monotone}")

    # separation: fold into the three bands the app actually shows
    safe = probability < 0.05
    danger = probability >= 0.20
    print(f"\n--- the app's two decisions ---")
    print(f"  'safe'   n={int(safe.sum()):6,}  real KSI rate {y[safe].mean():.3f}")
    print(f"  'danger' n={int(danger.sum()):6,}  real KSI rate {y[danger].mean():.3f}")
    ratio = y[danger].mean() / max(y[safe].mean(), 1e-9)
    print(f"  a danger-band trip is {ratio:.1f}x more likely to involve a serious injury")

    # the top band is where a safety product earns its keep
    top = probability >= 0.40
    if top.any():
        print(f"  top band (>=0.40): {int(top.sum()):,} trips, {y[top].mean():.1%} really KSI "
              f"(recall over all KSI: {(y[top].sum() / y.sum()):.1%})")

    # calibration error on the test year - the number that actually has to be small
    mean_predicted, fraction_positive = calibration_curve(y, probability, n_bins=10, strategy="quantile")
    ece = float(np.average(np.abs(mean_predicted - fraction_positive),
                          weights=np.histogram(probability, bins=10, range=(0, 1))[0][:len(mean_predicted)]))
    print(f"\ncalibration error (ECE, 10 quantile bins): {ece:.4f}")
    print(f"Brier score: {float(np.mean((probability - y) ** 2)):.4f}  "
          f"(always-{y.mean():.3f} baseline: {float(np.mean((y.mean() - y) ** 2)):.4f})")

    out = REPO_ROOT / "data" / "band_report.json"
    out.write_text(json.dumps({
        "test_year": 2025, "n": int(len(y)), "base_rate": round(float(y.mean()), 4),
        "bands": rows, "monotone": monotone, "ece": round(ece, 4),
        "danger_vs_safe_ratio": round(float(ratio), 2),
    }, indent=2) + "\n", encoding="utf-8")
    print(f"\nwritten {out}")


if __name__ == "__main__":
    main()
