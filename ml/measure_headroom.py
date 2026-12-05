"""How much can the score actually improve? One feature group at a time.

The shipped contract (`backend/models/features.json`) allows ten request-time inputs.
This script measures what the same model reaches when it is fed more of what STATS19
actually contains, so the ceiling stops being an opinion:

  A  contract        - exactly the ten declared inputs
  B  + person        - sex, exact age, deprivation decile of the casualty
  C  + vehicle       - age, engine size, propulsion, driver sex/age/deprivation
  D  + post-crash    - manoeuvre, impact point, skidding, junction location  (leakage)
  E  collisions only - collision_severity target, one row per collision, ALL its codes

Group D is included to answer "what would it take to reach 90%", not to be shipped.

Usage (from the repository root):
  python ml/measure_headroom.py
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
    f1_score,
    precision_score,
    recall_score,
    roc_auc_score,
)
from sklearn.preprocessing import OneHotEncoder

REPO_ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(REPO_ROOT / "ml"))

from dataset import TARGET, load_stats19  # noqa: E402
from features import DesignEncoder, load_spec  # noqa: E402

CONTRACT = ["hour", "day_of_week", "transport_mode", "age_band", "light_conditions",
            "weather_conditions", "road_surface_conditions", "road_type", "junction_detail",
            "speed_limit"]

PERSON_COLUMNS = ["sex_of_casualty", "age_of_casualty", "casualty_imd_decile"]
VEHICLE_COLUMNS = ["age_of_vehicle", "engine_capacity_cc", "propulsion_code",
                   "sex_of_driver", "age_of_driver", "driver_imd_decile"]
POSTCRASH_COLUMNS = ["vehicle_manoeuvre", "first_point_of_impact", "skidding_and_overturning",
                     "junction_location", "hit_object_in_carriageway", "vehicle_leaving_carriageway"]


def _read(path: Path, columns: list[str] | None = None) -> pd.DataFrame:
    for encoding in ("utf-8", "latin-1"):
        try:
            return pd.read_csv(path, low_memory=False, encoding=encoding, usecols=columns)
        except UnicodeDecodeError:
            continue
    raise SystemExit(f"cannot decode {path}")


def build_frame(collisions: Path, casualties: Path, vehicles: Path) -> pd.DataFrame:
    """Build the frame directly: casualty rows + their vehicle + their collision.

    `load_stats19` is not reused here because this script needs the extra columns
    it deliberately drops; the contract columns are produced by the same codebook
    maps so group A still means "exactly what ships".
    """
    import dataset as ds

    cas = _read(casualties)
    veh = _read(vehicles)
    col = _read(collisions)
    for frame in (cas, veh, col):
        frame["collision_index"] = frame["collision_index"].astype(str)

    # collisions -> the contract's condition columns
    conditions = col[["collision_index", "date", "time", "collision_severity", "speed_limit",
                      "road_type", "junction_detail", "junction_detail_historic",
                      "light_conditions", "weather_conditions", "road_surface_conditions"]].copy()
    conditions["hour"] = pd.to_numeric(conditions["time"].astype(str).str.slice(0, 2), errors="coerce")
    conditions["date"] = pd.to_datetime(conditions["date"], errors="coerce", dayfirst=True)
    conditions = conditions.dropna(subset=["date", "hour"])
    conditions["hour"] = conditions["hour"].astype(int).clip(0, 23)
    conditions["day_of_week"] = conditions["date"].dt.dayofweek + 1
    conditions["year"] = conditions["date"].dt.year
    conditions["month"] = conditions["date"].dt.month
    conditions["light_conditions"] = pd.to_numeric(conditions["light_conditions"], errors="coerce").map(ds.LIGHT).fillna("dark_unknown")
    conditions["weather_conditions"] = pd.to_numeric(conditions["weather_conditions"], errors="coerce").map(ds.WEATHER).fillna("other")
    conditions["road_surface_conditions"] = pd.to_numeric(conditions["road_surface_conditions"], errors="coerce").map(ds.SURFACE).fillna("other")
    conditions["road_type"] = pd.to_numeric(conditions["road_type"], errors="coerce").map(ds.ROAD_TYPE).fillna("unknown")
    conditions["junction_detail"] = ds._junction(conditions)
    conditions["speed_limit"] = ds._speed(conditions["speed_limit"])
    conditions["urban_or_rural"] = pd.to_numeric(col["urban_or_rural_area"], errors="coerce").map(ds.URBAN).fillna("unknown")
    conditions = conditions.drop(columns=["date", "time", "junction_detail_historic"])

    # casualties -> the person, the target, the transport mode
    cas["transport_mode"] = np.select(
        [pd.to_numeric(cas["casualty_type"], errors="coerce") == 0,
         pd.to_numeric(cas["casualty_type"], errors="coerce") == 1,
         pd.to_numeric(cas["casualty_type"], errors="coerce").isin([2, 3, 4, 5, 23, 97])],
        ["walking", "bicycle", "motorcycle"], default="car",
    )
    pedestrians = pd.to_numeric(cas["casualty_class"], errors="coerce") == 3
    cas.loc[pedestrians, "transport_mode"] = "walking"
    cas["age_band"] = pd.to_numeric(cas["age_band_of_casualty"], errors="coerce").map(ds.AGE_BAND)
    cas[TARGET] = pd.to_numeric(cas["casualty_severity"], errors="coerce").isin([1, 2]).astype(int)

    vehicle_columns = [c for c in VEHICLE_COLUMNS + POSTCRASH_COLUMNS if c in veh.columns]
    person_columns = [c for c in PERSON_COLUMNS if c in cas.columns]
    veh_slim = veh[["collision_index", "vehicle_reference"] + vehicle_columns]
    veh_slim = veh_slim.drop_duplicates(["collision_index", "vehicle_reference"], keep="first")

    frame = cas[["collision_index", "vehicle_reference", "transport_mode", "age_band",
                 TARGET] + person_columns]
    frame = frame.merge(veh_slim, on=["collision_index", "vehicle_reference"], how="left")
    frame = frame.merge(conditions, on="collision_index", how="inner")
    frame = frame.dropna(subset=["age_band"]).reset_index(drop=True)
    return frame


def evaluate(x_fit, y_fit, x_test, y_test, seed: int) -> dict:
    model = LogisticRegression(max_iter=3000, C=1.0, class_weight="balanced", solver="saga", n_jobs=-1)
    model.fit(x_fit, y_fit)
    probability = model.predict_proba(x_test)[:, 1]

    best = {"threshold": 0.5, "accuracy": -1.0}
    for threshold in np.arange(0.05, 0.96, 0.01):
        labels = (probability >= threshold).astype(int)
        acc = float(accuracy_score(y_test, labels))
        if acc > best["accuracy"]:
            best = {"threshold": round(float(threshold), 2), "accuracy": round(acc, 4)}

    labels = (probability >= best["threshold"]).astype(int)
    at_90 = 0.05
    for threshold in np.arange(0.95, 0.04, -0.01):
        if recall_score(y_test, (probability >= threshold).astype(int), zero_division=0) >= 0.90:
            at_90 = float(threshold)
            break
    rec90 = (probability >= at_90).astype(int)

    return {
        "best_accuracy": best["accuracy"],
        "best_threshold": best["threshold"],
        "acc_recall": round(float(recall_score(y_test, labels, zero_division=0)), 4),
        "acc_precision": round(float(precision_score(y_test, labels, zero_division=0)), 4),
        "roc_auc": round(float(roc_auc_score(y_test, probability)), 4),
        "pr_auc": round(float(average_precision_score(y_test, probability)), 4),
        "balanced_accuracy": round(float(balanced_accuracy_score(y_test, labels)), 4),
        "recall90_threshold": round(at_90, 2),
        "recall90_precision": round(float(precision_score(y_test, rec90, zero_division=0)), 4),
        "recall90_accuracy": round(float(accuracy_score(y_test, rec90)), 4),
        "recall90_f1": round(float(f1_score(y_test, rec90, zero_division=0)), 4),
    }


def main() -> None:
    parser = argparse.ArgumentParser(description="Measure how much each feature group adds")
    parser.add_argument("--collisions", default=str(REPO_ROOT / "data/dft-road-casualty-statistics-collision-last-5-years.csv"))
    parser.add_argument("--casualties", default=str(REPO_ROOT / "data/dft-road-casualty-statistics-casualty-last-5-years.csv"))
    parser.add_argument("--vehicles", default=str(REPO_ROOT / "data/dft-road-casualty-statistics-vehicle-last-5-years.csv"))
    parser.add_argument("--frame", default=str(REPO_ROOT / "data/headroom_frame.pkl"))
    parser.add_argument("--seed", type=int, default=20261203)
    args = parser.parse_args()

    cache = Path(args.frame)
    if cache.exists():
        print(f"loading {cache}")
        frame = pd.read_pickle(cache)
    else:
        frame = build_frame(Path(args.collisions), Path(args.casualties), Path(args.vehicles))
        frame.to_pickle(cache)
    print(f"frame {frame.shape}, KSI {frame[TARGET].mean():.3f}")

    spec = load_spec()
    train_mask = frame["year"] <= 2023
    calib_mask = frame["year"] == 2024
    test_mask = frame["year"] == 2025
    fit_part = frame[train_mask | calib_mask]
    test_part = frame[test_mask]
    y_fit, y_test = fit_part[TARGET].to_numpy(), test_part[TARGET].to_numpy()
    print(f"fit {len(fit_part):,}  test {len(test_part):,}  test KSI {y_test.mean():.3f}")

    results: list[dict] = []

    # A - the shipped contract, through its own encoder
    encoder = DesignEncoder(spec).fit(fit_part)
    results.append({"group": "A contract (10 features)",
                    **evaluate(encoder.transform(fit_part), y_fit, encoder.transform(test_part), y_test, args.seed)})

    groups = [
        ("B + person", PERSON_COLUMNS),
        ("C + vehicle", PERSON_COLUMNS + VEHICLE_COLUMNS),
        ("D + post-crash (leakage)", PERSON_COLUMNS + VEHICLE_COLUMNS + POSTCRASH_COLUMNS),
    ]

    base = encoder.transform(fit_part)
    base_test = encoder.transform(test_part)
    for label, columns in groups:
        present = [c for c in columns if c in frame.columns]
        if not present:
            print(f"skip {label}: no columns")
            continue
        one_hot = OneHotEncoder(handle_unknown="ignore", min_frequency=0.002, sparse_output=False)
        extra_fit = one_hot.fit_transform(fit_part[present].astype(str))
        extra_test = one_hot.transform(test_part[present].astype(str))
        x_fit = np.hstack([base, extra_fit])
        x_test = np.hstack([base_test, extra_test])
        print(f"{label}: +{extra_fit.shape[1]} columns")
        results.append({"group": label, **evaluate(x_fit, y_fit, x_test, y_test, args.seed)})

    # E - random forest on group D, the strongest thing available
    present = [c for c in PERSON_COLUMNS + VEHICLE_COLUMNS + POSTCRASH_COLUMNS if c in frame.columns]
    one_hot = OneHotEncoder(handle_unknown="ignore", min_frequency=0.002, sparse_output=False)
    x_fit = np.hstack([base, one_hot.fit_transform(fit_part[present].astype(str))])
    x_test = np.hstack([base_test, one_hot.transform(test_part[present].astype(str))])
    forest = RandomForestClassifier(n_estimators=400, max_depth=20, min_samples_leaf=5,
                                    class_weight="balanced", n_jobs=-1, random_state=args.seed)
    forest.fit(x_fit, y_fit)
    probability = forest.predict_proba(x_test)[:, 1]
    best = {"threshold": 0.5, "accuracy": -1.0}
    for threshold in np.arange(0.05, 0.96, 0.01):
        acc = float(accuracy_score(y_test, (probability >= threshold).astype(int)))
        if acc > best["accuracy"]:
            best = {"threshold": round(float(threshold), 2), "accuracy": round(acc, 4)}
    labels = (probability >= best["threshold"]).astype(int)
    results.append({
        "group": "E forest on D",
        "best_accuracy": best["accuracy"], "best_threshold": best["threshold"],
        "acc_recall": round(float(recall_score(y_test, labels, zero_division=0)), 4),
        "acc_precision": round(float(precision_score(y_test, labels, zero_division=0)), 4),
        "roc_auc": round(float(roc_auc_score(y_test, probability)), 4),
        "pr_auc": round(float(average_precision_score(y_test, probability)), 4),
        "balanced_accuracy": round(float(balanced_accuracy_score(y_test, labels)), 4),
        "recall90_threshold": None, "recall90_precision": None,
        "recall90_accuracy": None, "recall90_f1": None,
    })

    table = pd.DataFrame(results)
    print()
    print(table.to_string(index=False))
    out = REPO_ROOT / "data" / "headroom.csv"
    table.to_csv(out, index=False)
    print(f"\nwritten {out}")


if __name__ == "__main__":
    main()
