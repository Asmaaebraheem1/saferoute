"""STATS19 loader plus a deterministic demo generator.

Two sources, one schema:
  * `load_stats19(...)` reads the three DfT CSVs (collision / vehicle / casualty).
  * `make_demo_frame(...)` synthesises the same columns with a fixed seed so the
    pipeline can be trained and demoed without downloading 0.5 M rows.

Only collision-level, pre-crash fields are kept. Anything measured after or
because of the crash (casualty counts, police attendance, enhanced severity) is
leakage and is dropped here, not in the model.
"""

from __future__ import annotations

import argparse
from pathlib import Path

import numpy as np
import pandas as pd

TARGET = "ksi"

# STATS19 codebooks -> our enums (unknown values become the explicit unknown code)
LIGHT = {1: "daylight", 4: "dark_lit", 5: "dark_unlit", 6: "dark_unlit", 7: "dark_unknown"}
WEATHER = {
    1: "fine",
    2: "rain",
    3: "snow",
    4: "wind",  # fine + high winds
    5: "rain",  # rain + high winds
    6: "snow",  # snow + high winds
    7: "fog",
    8: "other",
    9: "other",
}
SURFACE = {1: "dry", 2: "wet", 3: "snow", 4: "other", 5: "flood", 6: "other", 7: "other", 9: "other"}
ROAD_TYPE = {
    1: "roundabout",
    2: "one_way",
    3: "dual_carriageway",
    6: "single_carriageway",
    7: "slip_road",
    9: "unknown",
    12: "one_way",
}
# Two codebooks: the 2024 specification replaced `junction_detail`. Roundabouts are no
# longer a junction code at all - they moved to `road_type = 1` - so `junction_detail`
# can never produce "roundabout" from 2024 onwards.
JUNCTION = {  # 2024 specification, used by the `junction_detail` column
    0: "not_at_junction",
    13: "t_junction",
    16: "crossroads",
    17: "other",  # junction with more than four arms
    18: "private_drive",
    19: "other",
    99: "other",
}
JUNCTION_HISTORIC = {  # 2011-2023 specification (`junction_detail_historic`)
    0: "not_at_junction",
    1: "roundabout",
    2: "other",
    3: "t_junction",
    5: "other",
    6: "crossroads",
    7: "other",
    8: "private_drive",
    9: "other",
    99: "other",
}
URBAN = {1: "urban", 2: "rural", 3: "unknown"}

# vehicle_type -> the app's four travel modes. Pedestrians only exist in the casualty
# file (casualty_type = 0), so "walking" never comes from this map.
MOTORCYCLE_TYPES = {2, 3, 4, 5, 23, 97, 103, 104, 105, 106}
BICYCLE_TYPES = {1}

# age_band_of_driver / age_band_of_casualty -> the app's six bands. The DfT bands are
# 0-5, 6-10, 11-15, 16-20, 21-25, 26-35, 36-45, 46-55, 56-65, 66-75, 75+; the first
# three are below the app's youngest band, so those rows are dropped, not rounded.
AGE_BAND = {
    4: "16-24",  # 16-20 (+ 21-25, which straddles the boundary)
    5: "16-24",
    6: "25-34",
    7: "35-44",
    8: "45-54",
    9: "55-64",
    10: "65+",
    11: "65+",
}

COLLISION_COLUMNS = [
    "collision_index",
    "date",
    "time",
    "latitude",
    "longitude",
    "collision_severity",
    "speed_limit",
    "road_type",
    "junction_detail",
    "light_conditions",
    "weather_conditions",
    "road_surface_conditions",
    "urban_or_rural_area",
    "number_of_vehicles",
    "number_of_casualties",
]

AGGREGATES = [
    "hour",
    "day_of_week",
    "month",
    "year",
    "transport_mode",
    "age_band",
    "light_conditions",
    "weather_conditions",
    "road_surface_conditions",
    "road_type",
    "junction_detail",
    "speed_limit",
    TARGET,
]

SPEED_LIMITS = (20, 30, 40, 50, 60, 70)  # what features.json declares
DEFAULT_AGE_BAND = "25-34"  # used only when no age column is available


def _read(path: Path) -> pd.DataFrame:
    for encoding in ("utf-8", "latin-1", "cp1252"):
        try:
            return pd.read_csv(path, low_memory=False, encoding=encoding)
        except UnicodeDecodeError:
            continue
    raise SystemExit(f"cannot decode {path} - export it as UTF-8 or latin-1")


def _paths(source: str | Path | list[str | Path] | None) -> list[Path]:
    """Accept one file, a comma/space separated list, or a glob."""
    if not source:
        return []
    items = source if isinstance(source, list) else [source]
    found: list[Path] = []
    for item in items:
        for piece in str(item).replace(",", " ").split():
            path = Path(piece)
            matches = sorted(path.parent.glob(path.name)) if any(ch in path.name for ch in "*?[") else [path]
            for match in matches:
                if not match.exists():
                    raise SystemExit(f"no such file: {match}")
                if match not in found:
                    found.append(match)
    return found


def _read_many(source: str | Path | list[str | Path] | None, required: list[str], label: str) -> pd.DataFrame:
    paths = _paths(source)
    if not paths:
        return pd.DataFrame()
    frames = []
    for path in paths:
        chunk = _read(path)
        missing = [column for column in required if column not in chunk.columns]
        if missing:
            raise SystemExit(f"{path.name}: missing {label} columns {missing}")
        frames.append(chunk)
    return pd.concat(frames, ignore_index=True) if len(frames) > 1 else frames[0]


def _speed(series: pd.Series) -> pd.Series:
    """Keep only the limits features.json declares; anything else becomes missing."""
    values = pd.to_numeric(series, errors="coerce")
    return values.where(values.isin(SPEED_LIMITS))


def _junction(frame: pd.DataFrame) -> pd.Series:
    """Use the 2024 codebook when the file has it, else the historic one."""
    if "junction_detail" in frame.columns:
        codes = pd.to_numeric(frame["junction_detail"], errors="coerce")
        mapped = codes.map(JUNCTION)
        if mapped.notna().any():
            return mapped.fillna("other")
    if "junction_detail_historic" in frame.columns:
        codes = pd.to_numeric(frame["junction_detail_historic"], errors="coerce")
        return codes.map(JUNCTION_HISTORIC).fillna("other")
    return pd.Series("other", index=frame.index)


def _collisions(source, label: str = "collision") -> pd.DataFrame:
    frame = _read_many(source, COLLISION_COLUMNS, label)
    if frame.empty:
        return frame
    frame = frame[COLLISION_COLUMNS].copy()
    frame["collision_index"] = frame["collision_index"].astype(str)
    frame["date"] = pd.to_datetime(frame["date"], errors="coerce", dayfirst=True)
    frame = frame.dropna(subset=["date"])
    frame["hour"] = pd.to_numeric(frame["time"].astype(str).str.slice(0, 2), errors="coerce")
    frame = frame.dropna(subset=["hour"])
    frame["hour"] = frame["hour"].astype(int).clip(0, 23)
    # day_of_week is always ISO (1 = Monday) so it matches the app's picker.
    frame["day_of_week"] = frame["date"].dt.dayofweek + 1
    frame["month"] = frame["date"].dt.month
    frame["year"] = frame["date"].dt.year

    severity = pd.to_numeric(frame["collision_severity"], errors="coerce")
    frame["severity_code"] = severity
    frame["collision_ksi"] = severity.isin([1, 2]).astype(int)

    frame["light_conditions"] = pd.to_numeric(frame["light_conditions"], errors="coerce").map(LIGHT).fillna("dark_unknown")
    frame["weather_conditions"] = pd.to_numeric(frame["weather_conditions"], errors="coerce").map(WEATHER).fillna("other")
    frame["road_surface_conditions"] = pd.to_numeric(frame["road_surface_conditions"], errors="coerce").map(SURFACE).fillna("other")
    frame["road_type"] = pd.to_numeric(frame["road_type"], errors="coerce").map(ROAD_TYPE).fillna("unknown")
    frame["junction_detail"] = _junction(frame)
    frame["urban_or_rural"] = pd.to_numeric(frame["urban_or_rural_area"], errors="coerce").map(URBAN).fillna("unknown")
    frame["speed_limit"] = _speed(frame["speed_limit"])
    return frame.reset_index(drop=True)


def _vehicle_mode(type_code: pd.Series) -> pd.Series:
    return np.where(
        type_code.isin(BICYCLE_TYPES),
        "bicycle",
        np.where(type_code.isin(MOTORCYCLE_TYPES), "motorcycle", "car"),
    )


def load_stats19(
    collisions_csv,
    vehicle_csv=None,
    casualty_csv=None,
) -> pd.DataFrame:
    """Build the training frame from the DfT files.

    * with a casualty file the frame is **one row per casualty** and the target is that
      casualty's own severity - the only honest way to train `transport_mode` and
      `age_band`, because those are properties of the person, not of the collision.
    * without it the frame is one row per collision, and the first vehicle supplies the
      mode and its driver's age band.
    """
    collisions = _collisions(collisions_csv)
    if collisions.empty:
        raise SystemExit("no collision rows - check --collisions")

    casualties = _read_many(casualty_csv, ["collision_index", "casualty_type", "casualty_severity"], "casualty")
    if not casualties.empty:
        casualties = casualties.copy()
        casualties["collision_index"] = casualties["collision_index"].astype(str)
        type_code = pd.to_numeric(casualties["casualty_type"], errors="coerce")
        # casualty_type 0 is the only place a pedestrian appears in STATS19
        casualties["transport_mode"] = np.select(
            [type_code == 0, type_code.isin(BICYCLE_TYPES), type_code.isin(MOTORCYCLE_TYPES)],
            ["walking", "bicycle", "motorcycle"],
            default="car",
        )
        if "casualty_class" in casualties.columns:
            pedestrians = pd.to_numeric(casualties["casualty_class"], errors="coerce") == 3
            casualties.loc[pedestrians, "transport_mode"] = "walking"
        if "age_band_of_casualty" in casualties.columns:
            casualties["age_band"] = pd.to_numeric(casualties["age_band_of_casualty"], errors="coerce").map(AGE_BAND)
        else:
            casualties["age_band"] = DEFAULT_AGE_BAND
        severity = pd.to_numeric(casualties["casualty_severity"], errors="coerce")
        casualties[TARGET] = severity.isin([1, 2]).astype(int)

        keep = ["collision_index", "transport_mode", "age_band", TARGET]
        frame = collisions.merge(casualties[keep], on="collision_index", how="inner")
        if frame.empty:
            raise SystemExit("the casualty and collision files share no collision_index values")
        frame = frame.dropna(subset=["age_band"])
        return frame.reset_index(drop=True)

    # collision level: the first vehicle carries the mode and the driver's age band
    mode = pd.Series("car", index=collisions.index)
    age_band = pd.Series(DEFAULT_AGE_BAND, index=collisions.index)
    vehicles = _read_many(vehicle_csv, ["collision_index", "vehicle_type"], "vehicle")
    if not vehicles.empty:
        vehicles = vehicles.copy()
        vehicles["collision_index"] = vehicles["collision_index"].astype(str)
        vehicles["transport_mode"] = _vehicle_mode(pd.to_numeric(vehicles["vehicle_type"], errors="coerce"))
        if "age_band_of_driver" in vehicles.columns:
            vehicles["age_band"] = pd.to_numeric(vehicles["age_band_of_driver"], errors="coerce").map(AGE_BAND)
        else:
            vehicles["age_band"] = DEFAULT_AGE_BAND
        vehicles = vehicles.sort_values(["collision_index"]).drop_duplicates("collision_index", keep="first")
        lookup = vehicles.set_index("collision_index")
        mode = collisions["collision_index"].map(lookup["transport_mode"]).fillna("car")
        age_band = collisions["collision_index"].map(lookup["age_band"]).fillna(DEFAULT_AGE_BAND)

    collisions["transport_mode"] = mode
    collisions["age_band"] = age_band
    collisions[TARGET] = collisions["collision_ksi"]
    return collisions.reset_index(drop=True)


def make_demo_frame(rows: int = 60000, seed: int = 20261203) -> pd.DataFrame:
    """Same distributions as the backend seed, so metrics look believable."""
    rng = np.random.default_rng(seed)
    hour = rng.choice(
        [7, 8, 9, 12, 15, 17, 18, 19, 22, 23, 2],
        size=rows,
        p=[0.10, 0.12, 0.08, 0.07, 0.09, 0.13, 0.14, 0.09, 0.07, 0.06, 0.05],
    )
    year = rng.choice([2021, 2022, 2023, 2024, 2025], size=rows, p=[0.19, 0.2, 0.21, 0.2, 0.2])
    light = np.where((hour >= 7) & (hour <= 17), "daylight", rng.choice(["dark_lit", "dark_unlit", "dark_unknown"], size=rows, p=[0.72, 0.2, 0.08]))
    weather = rng.choice(["fine", "rain", "snow", "fog", "wind", "other"], size=rows, p=[0.62, 0.2, 0.04, 0.05, 0.05, 0.04])
    surface = np.where(weather == "fine", "dry", rng.choice(["wet", "snow", "flood", "other"], size=rows, p=[0.62, 0.1, 0.05, 0.23]))
    road_type = rng.choice(["single_carriageway", "dual_carriageway", "roundabout", "one_way", "slip_road"], size=rows, p=[0.55, 0.2, 0.1, 0.1, 0.05])
    junction = rng.choice(["not_at_junction", "roundabout", "t_junction", "crossroads", "private_drive", "other"], size=rows, p=[0.55, 0.08, 0.22, 0.1, 0.03, 0.02])
    speed = rng.choice([20, 30, 40, 50, 60, 70], size=rows, p=[0.12, 0.48, 0.16, 0.12, 0.08, 0.04])
    mode = rng.choice(["car", "motorcycle", "bicycle", "walking"], size=rows, p=[0.7, 0.1, 0.08, 0.12])
    age_band = rng.choice(["16-24", "25-34", "35-44", "45-54", "55-64", "65+"], size=rows, p=[0.18, 0.26, 0.22, 0.18, 0.11, 0.05])

    logit = (
        -1.62
        + 0.45 * np.isin(light, ["dark_lit", "dark_unlit", "dark_unknown"])
        + 0.40 * np.isin(weather, ["rain", "snow", "fog"])
        + 0.30 * np.isin(surface, ["wet", "snow", "flood"])
        + 0.55 * (speed >= 50)
        + 0.35 * (speed >= 60)
        + 0.55 * np.isin(mode, ["motorcycle", "bicycle", "walking"])
        + 0.25 * np.isin(junction, ["t_junction", "crossroads"])
        + 0.20 * (road_type == "single_carriageway")
        + 0.15 * np.isin(age_band, ["16-24", "65+"])
        + 0.20 * ((hour >= 22) | (hour <= 4))
    )
    probability = 1 / (1 + np.exp(-logit))
    ksi = (rng.random(rows) < probability).astype(int)

    return pd.DataFrame(
        {
            "collision_index": [f"demo-{index:06d}" for index in range(rows)],
            "year": year,
            "month": rng.integers(1, 13, size=rows),
            "day_of_week": rng.integers(1, 8, size=rows),
            "hour": hour,
            "transport_mode": mode,
            "age_band": age_band,
            "light_conditions": light,
            "weather_conditions": weather,
            "road_surface_conditions": surface,
            "road_type": road_type,
            "junction_detail": junction,
            "speed_limit": speed.astype(float),
            "urban_or_rural": rng.choice(["urban", "rural", "unknown"], size=rows, p=[0.78, 0.2, 0.02]),
            TARGET: ksi,
        }
    )


def prepare(
    csv: str | None,
    rows: int,
    seed: int,
    vehicles: str | None = None,
    casualties: str | None = None,
) -> pd.DataFrame:
    if csv:
        return load_stats19(csv, vehicle_csv=vehicles, casualty_csv=casualties)
    return make_demo_frame(rows=rows, seed=seed)


def main() -> None:
    parser = argparse.ArgumentParser(description="Inspect the training frame")
    parser.add_argument("--collisions", help="STATS19 collision CSV (file, list or glob)")
    parser.add_argument("--vehicles", help="STATS19 vehicle CSV - supplies transport_mode/age_band")
    parser.add_argument("--casualties", help="STATS19 casualty CSV - one row per casualty, own severity")
    parser.add_argument("--demo-rows", type=int, default=5000)
    args = parser.parse_args()
    frame = prepare(args.collisions, args.demo_rows, 20261203, args.vehicles, args.casualties)
    print(frame.shape)
    print(frame[AGGREGATES].head())
    print("KSI rate:", round(frame[TARGET].mean(), 3))
    for column in ("transport_mode", "age_band", "junction_detail", "road_type", "weather_conditions"):
        if column in frame.columns:
            print(f"\n{column}:")
            print(frame[column].value_counts(dropna=False).head(10).to_string())


if __name__ == "__main__":
    main()
