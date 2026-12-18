"""How many probability points does the weather actually move?

Takes the shipped model's weather weights, converts the difference between a given
condition and `fine` into a change in the KSI probability at a typical baseline.
"""

from __future__ import annotations

import json
import math
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
model = json.loads((ROOT / "backend/models/severity_ksi.json").read_text(encoding="utf-8"))

weights = {
    t["value"]: float(t["weight"])
    for t in model["terms"]
    if t["feature"] == "weather_conditions"
}
intercept = float(model["intercept"])
threshold = float(model["threshold"])

print("weather weights:", {k: round(v, 4) for k, v in weights.items()})
print()


def prob(logit: float) -> float:
    return 1.0 / (1.0 + math.exp(-logit))


# A trip that would otherwise sit at 20% risk - a typical flagged journey.
base_logit = math.log(0.20 / 0.80)
print(f"baseline scenario: logit {base_logit:+.3f} -> p = {prob(base_logit):.4f}")
print()
print(f"{'condition':<8} {'weight':>8} {'vs fine':>9} {'p':>9} {'delta':>9}")
for name, w in sorted(weights.items(), key=lambda kv: -kv[1]):
    delta = w - weights["fine"]
    p = prob(base_logit + delta)
    print(f"{name:<8} {w:+8.4f} {delta:+9.4f} {p:9.4f} {(p - 0.20) * 100:+8.2f} pp")
print()

# For scale: the biggest single factor in the model.
other = {
    t["value"]: float(t["weight"])
    for t in model["terms"]
    if t["feature"] == "transport_mode"
}
span = other["motorcycle"] - other["car"]
print(f"for scale: motorcycle vs car spans {span:+.4f} log-odds")
print(f"           rain vs fine spans  {weights['rain'] - weights['fine']:+.4f} log-odds")
print(f"           wind vs fine spans  {weights['wind'] - weights['fine']:+.4f} log-odds")
print(f"           ratio motorcycle:freeze = {span / abs(weights['rain'] - weights['fine']):.1f}x")
print()
print(f"threshold = {threshold}  intercept = {intercept}")
