"""How much does the weather actually move the outcome in the training data?

For every weather condition: how many casualties, and what share of them were KSI
(killed or seriously injured). This is the evidence behind the `weather_conditions`
weights in the shipped model, and the answer to "why is rain not worth sending".
"""

from __future__ import annotations

import json
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / "data"

frame = pd.read_pickle(DATA / "frame.pkl")
print("rows:", len(frame))
print("columns:", [c for c in frame.columns if "weather" in c or c == "ksi"])
print()

if "ksi" not in frame.columns:
    raise SystemExit("frame.pkl has no `ksi` column")

base = frame["ksi"].mean()
print(f"base rate (all casualties) : {base:.4f}  ({base*100:.2f}%)")
print()

g = (
    frame.groupby("weather_conditions")["ksi"]
    .agg(["count", "mean"])
    .sort_values("mean", ascending=False)
)
g["share_of_rows"] = g["count"] / len(frame)
g["lift_vs_base"] = g["mean"] / base
g["ksis"] = (g["count"] * g["mean"]).round(0).astype(int)

pd.set_option("display.width", 120)
print(g.to_string())
print()

# Same cut restricted to the test year, so the claim is not just an artefact of pooling.
if "year" in frame.columns:
    test = frame[frame["year"] == 2025]
    base_t = test["ksi"].mean()
    gt = test.groupby("weather_conditions")["ksi"].agg(["count", "mean"])
    gt["lift_vs_base"] = gt["mean"] / base_t
    print("--- 2025 only ---")
    print(f"base rate 2025: {base_t:.4f}")
    print(gt.sort_values("mean", ascending=False).to_string())
    print()

out = {
    "base_rate": float(base),
    "by_weather": {
        str(k): {
            "count": int(v["count"]),
            "ksi_rate": float(v["mean"]),
            "lift_vs_base": float(v["lift_vs_base"]),
        }
        for k, v in g.iterrows()
    },
    "model_weights": {
        t["value"]: float(t["weight"])
        for t in json.loads((ROOT / "backend/models/severity_ksi.json").read_text(encoding="utf-8"))["terms"]
        if t["feature"] == "weather_conditions"
    },
}
(DATA / "weather_report.json").write_text(json.dumps(out, indent=2), encoding="utf-8")
print("wrote data/weather_report.json")
