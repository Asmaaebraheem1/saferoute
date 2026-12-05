# Training data — which DfT files feed the model

The model contract is [`backend/models/features.json`](../backend/models/features.json). Every
input it declares has to come from a **pre-crash** column of the DfT road-safety open data
(STATS19), otherwise the model learns a leak instead of a relationship.

Source page: <https://www.gov.uk/government/statistical-data-sets/road-safety-open-data>
Files live under `https://data.dft.gov.uk/road-accidents-safety-data/`.

## The short answer

| # | File | Size (2025 release) | What the model needs it for | Required? |
|---|---|---|---|---|
| 1 | `dft-road-casualty-statistics-collision-last-5-years.csv` | 97.7 MB | `hour`, `day_of_week`, `light_conditions`, `weather_conditions`, `road_surface_conditions`, `road_type`, `junction_detail`, `speed_limit` | **yes** |
| 2 | `dft-road-casualty-statistics-casualty-last-5-years.csv` | 53.7 MB | the target `ksi` + `transport_mode` + `age_band` | **yes** (recommended) |
| 3 | `dft-road-casualty-statistics-vehicle-last-5-years.csv` | 103.7 MB | `transport_mode` + `age_band_of_driver` **only** when you train on collisions (no casualty file) | optional |

Download all three and train:

```cmd
python ml\download_stats19.py
python ml\train_severity.py ^
  --collisions data\dft-road-casualty-statistics-collision-last-5-years.csv ^
  --casualties data\dft-road-casualty-statistics-casualty-last-5-years.csv ^
  --vehicles   data\dft-road-casualty-statistics-vehicle-last-5-years.csv ^
  --version 2026.12.1
```

The same loader accepts per-year files and globs
(`--collisions "data\dft-road-casualty-statistics-collision-202*.csv"`), so the five
`...-{2021..2025}.csv` files are an exact substitute for the `last-5-years` bundle.

## Why the casualty file, not just collisions

`transport_mode` and `age_band` describe **the person**, not the collision. A collision file has
no such column, so a collision-level frame has to guess from "the first vehicle" — which throws
away pedestrians, mixes a bus driver's age with a cyclist's, and makes `walking` unreachable.
The casualty file is one row per injured person with `casualty_type`, `casualty_class`,
`age_band_of_casualty` and their own `casualty_severity`, so each training row answers exactly
what the app asks: *"if a collision happened here and I travel like this, how bad would it be
for me?"* One row per casualty, target = that casualty's severity.

That is why the pipeline prefers casualties and only falls back to the vehicle file.

## Column by column

| `features.json` input | File | Column | Mapping the loader applies |
|---|---|---|---|
| `hour` | collision | `time` (`HH:MM`) | first two characters → 0-23 |
| `day_of_week` | collision | `date` | ISO weekday, 1 = Monday (the DfT `day_of_week` column is 1 = Sunday and is **not** used) |
| `transport_mode` | casualty | `casualty_type`, `casualty_class` | `0` / class `3` → `walking`; `1` → `bicycle`; `2-5, 23, 97` → `motorcycle`; everything else → `car` |
| `age_band` | casualty | `age_band_of_casualty` | `4,5`→`16-24`, `6`→`25-34`, `7`→`35-44`, `8`→`45-54`, `9`→`55-64`, `10,11`→`65+`; bands `1-3` (0-15) are dropped |
| `light_conditions` | collision | `light_conditions` | `1` daylight, `4` dark lit, `5` dark unlit, `6` dark unlit (no lighting), `7` dark unknown |
| `weather_conditions` | collision | `weather_conditions` | `1` fine, `2` rain, `3` snow, `4` **wind**, `5` rain, `6` snow, `7` fog, `8,9` other |
| `road_surface_conditions` | collision | `road_surface_conditions` | `1` dry, `2` wet, `3` snow, `4` other (frost/ice), `5` flood, `6,7,9` other |
| `road_type` | collision | `road_type` | `1` roundabout, `2` one-way, `3` dual, `6` single, `7` slip road, `9` unknown, `12` one-way |
| `junction_detail` | collision | `junction_detail`, else `junction_detail_historic` | see the 2024 re-code below |
| `speed_limit` | collision | `speed_limit` | only `20, 30, 40, 50, 60, 70` are kept; anything else becomes missing |
| **`ksi` (target)** | casualty | `casualty_severity` | `1` fatal and `2` serious → `1`; `3` slight → `0` |

With no casualty file the target falls back to `collision_severity` and the first vehicle supplies
`transport_mode` (`vehicle_type`) and `age_band` (`age_band_of_driver`).

## Three codebook traps

1. **`junction_detail` changed codebook in the 2024 specification.** Rows from 2021 onwards already
   use the new codes: `0` not at junction, `13` T/staggered, `16` crossroads, `17` more than four
   arms, `18` private drive, `19` other. The old `junction_detail` values (`1` roundabout,
   `3` T, `6` crossroads, …) only exist in `junction_detail_historic`.
   **Roundabouts are no longer a junction code at all** — they moved to `road_type = 1`, so a
   2021+ file can never yield `junction_detail = "roundabout"`. The loader reads the new column
   first and falls back to the historic one; the model keeps a zero-weight `roundabout` term so the
   app's enum still matches.
2. **`weather_conditions` 4/5/6 are the "with high winds" variants** (`4` fine + high winds,
   `5` rain + high winds, `6` snow + high winds). They are the only place the app's `wind` value
   can come from, so `4` maps to `wind` rather than `fine`.
3. **`-1` everywhere means "data missing or out of range"**, and it is common in 2024-25 because
   forces were still migrating. It is mapped to the explicit unknown value, never to a real
   category, so it cannot bias a class.

## What must never be used (leakage)

`number_of_casualties`, `number_of_vehicles`, `did_police_officer_attend_scene_of_accident`,
`enhanced_severity_collision`, `collision_injury_based`, `collision_adjusted_severity_*`,
`casualty_adjusted_severity_*`, `casualty_class` as a *feature* (it is only used to detect
pedestrians), and anything else measured because the crash happened. The first four are listed in
`features.json > excluded_leakage` and asserted by
`backend/tests/unit/test_feature_contract.py`.

## Files you do **not** need

| File | Why not |
|---|---|
| `...-1979-latest-published-year.csv` | 40+ years of retired codebooks; ~1 GB, and half the columns change meaning across revisions |
| `...-provisional-2026.csv` | incomplete year, published for monitoring — it would poison the time-ordered test split |
| `collision/vehicle/casualty-historical-revisions.csv` | corrections to old years, already folded into the current files |
| `dft-road-casualty-statistics-adjustments-*` (.docx) | methodology note for the severity-adjustment columns, which are leakage |
| `data-guide-2025.xlsx` | code lists only — keep it open while reading the mapping above, never train on it |
| `...-collision-2020.csv` and older | pre-2021 files use the retired junction/road-type codebooks |

## Choosing the threshold

`features.json` asks for a probability, but the app shows a risk band, so somebody has to pick the
cut. Two options are defensible and they are not the same model:

| goal | command | threshold | recall | precision | accuracy |
|---|---|---|---|---|---|
| balanced | `--target-recall 0.80` | 0.16 | 0.813 | 0.297 | 0.502 |
| **miss no serious injury** | `--target-recall 0.90` | **0.12** | **0.908** | 0.269 | 0.396 |

The shipped artifact uses **0.90**. Accuracy is not the metric here: 76.5% of casualties are slight,
so "never serious" already scores 0.765, and the best accuracy this feature set reaches is 0.769 -
at which point recall collapses to 0.098 and the app stops warning anyone. A safety product that
misses a fifth of serious injuries is worse than one that over-warns, so recall is pinned and
precision is reported honestly next to it (about 27%, i.e. three warnings in four are false alarms).

Which split? `ml/evaluate_splits.py` compares them: 70/30 and 80/20 land within 0.0001 of each other
on accuracy (0.7885 vs 0.7884) and within 0.0003 on PR-AUC, so the split is not what limits the
score - the feature contract is. The pipeline keeps the **time-ordered** split
(2021-23 / 2024 / 2025) because it is the only one that proves the model still works on a year it
has never seen, which is what a deployed model actually faces.

Related: #5, #6

## Licence and size rules

Open Government Licence v3.0 — attribution to DfT is required in anything published, and the raw
CSVs are **never committed** (`data/` is git-ignored, see [`agent.md`](../agent.md)). Only the
exported artifact (`backend/models/severity_ksi.json`, `metadata.json`) enters the repo.

Related: #5, #6
