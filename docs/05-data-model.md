# 05 — Data model

SQLite only (backend `backend/instance/saferoute.sqlite3`). Tables are `snake_case`, plural,
explicit integer `id` primary keys, UTC timestamps as ISO-8601 text, foreign keys enforced with
`PRAGMA foreign_keys=ON` on every connection, WAL enabled.

## Global invariants

1. **Timestamps are UTC** (`created_at`, `updated_at`, `occurred_at`, …); the client formats local.
2. **Enums are lowercase snake codes** (`slight`, `serious`, `fatal`, `ksi`, `safe`, `caution`,
   `danger`, `car`, `motorcycle`, `bicycle`, `walking`). Never localize a stored code.
3. **User-facing text is bilingual** (`*_en`, `*_ar`) for: `areas`, `alerts`, `hotspots.top_condition`,
   `settings` labels. Codes stay English.
4. **Soft delete only where history matters**: `users.is_active`, `areas.is_active`.
   Collisions and predictions are never deleted by the app.
5. `collisions.ksi` is derived at write time (`severity in ('serious','fatal')`) and is the model
   target; it is stored so aggregates stay cheap.
6. `hotspots.cell_id` is a stable hex cell key (`"{lat_bin}:{lng_bin}"` at H3-equivalent resolution 8,
   ~0.46 km²) so the app can cache cells between releases.
7. No personal data beyond `users.email` / `display_name` and `driver_profiles`. No location history
   is stored per user beyond the trip origin/destination area they chose.

## Tables

### `users`

| Column | Type | Null | Default | Notes |
|---|---|---|---|---|
| `id` | int | no | auto | PK |
| `email` | text | no | — | unique, lowercased |
| `password_hash` | text | no | — | `werkzeug.security` |
| `display_name` | text | no | — | 2..60 chars |
| `role` | text | no | `driver` | `driver` \| `admin` |
| `locale` | text | no | `ar` | `en` \| `ar` |
| `is_active` | bool | no | 1 | soft delete |
| `created_at` | text | no | now | UTC |
| `updated_at` | text | no | now | UTC |

Indexes: `ux_users_email` (unique).
Owner feature: `docs/features/01-auth.md`.

### `refresh_tokens`

| Column | Type | Null | Default | Notes |
|---|---|---|---|---|
| `id` | int | no | auto | PK |
| `user_id` | int | no | — | FK `users.id` ON DELETE CASCADE |
| `token_hash` | text | no | — | sha256 of the refresh JWT; raw token never stored |
| `expires_at` | text | no | — | UTC |
| `revoked_at` | text | yes | null | set on logout/rotation |
| `created_at` | text | no | now | UTC |

Indexes: `ix_refresh_tokens_user`, `ux_refresh_tokens_hash` (unique).

### `driver_profiles`

| Column | Type | Null | Default | Notes |
|---|---|---|---|---|
| `id` | int | no | auto | PK |
| `user_id` | int | no | — | FK, **unique** (1:1 with users) |
| `transport_mode` | text | no | `car` | `car` \| `motorcycle` \| `bicycle` \| `walking` |
| `age_band` | text | no | `25-34` | `16-24` \| `25-34` \| `35-44` \| `45-54` \| `55-64` \| `65+` |
| `home_area_id` | int | yes | null | FK `areas.id` |
| `created_at` / `updated_at` | text | no | now | UTC |

### `areas`

| Column | Type | Null | Default | Notes |
|---|---|---|---|---|
| `id` | int | no | auto | PK |
| `code` | text | no | — | unique slug, e.g. `london-camden` |
| `name_en` / `name_ar` | text | no | — | bilingual display name |
| `region_en` / `region_ar` | text | no | — | region / county |
| `lat` / `lng` | real | no | — | representative point |
| `population_band` | text | yes | null | `small` \| `medium` \| `large` |
| `is_active` | bool | no | 1 | soft delete |
| `created_at` / `updated_at` | text | no | now | UTC |

Indexes: `ux_areas_code` (unique), `ix_areas_name_en`.

### `collisions`

| Column | Type | Null | Default | Notes |
|---|---|---|---|---|
| `id` | int | no | auto | PK |
| `source_ref` | text | no | — | unique; STATS19 `collision_index` or seed key |
| `occurred_at` | text | no | — | UTC ISO |
| `year` | int | no | — | 2021..2025 |
| `month` | int | no | — | 1..12 |
| `day_of_week` | int | no | — | 1=Mon .. 7=Sun |
| `hour` | int | no | — | 0..23 |
| `longitude` / `latitude` | real | no | — | WGS84 |
| `severity` | text | no | — | `slight` \| `serious` \| `fatal` |
| `ksi` | bool | no | — | derived: severity in (serious, fatal) |
| `speed_limit` | int | yes | null | mph, `null` = unknown |
| `road_type` | text | yes | null | `single_carriageway` \| `dual_carriageway` \| `roundabout` \| `one_way` \| `slip_road` \| `unknown` |
| `junction_detail` | text | yes | null | `not_at_junction` \| `roundabout` \| `t_junction` \| `crossroads` \| `private_drive` \| `other` |
| `light_conditions` | text | yes | null | `daylight` \| `dark_lit` \| `dark_unlit` \| `dark_unknown` |
| `weather_conditions` | text | yes | null | `fine` \| `rain` \| `snow` \| `fog` \| `wind` \| `other` |
| `road_surface_conditions` | text | yes | null | `dry` \| `wet` \| `snow` \| `flood` \| `other` |
| `urban_or_rural` | text | yes | null | `urban` \| `rural` \| `unknown` |
| `number_of_vehicles` | int | no | 1 | ≥ 1 |
| `number_of_casualties` | int | no | 0 | **never** a model input (leakage) |
| `area_id` | int | yes | null | FK `areas.id` |
| `cell_id` | text | no | — | hotspot cell key |
| `created_at` | text | no | now | UTC |

Indexes: `ux_collisions_source` (unique), `ix_collisions_year`, `ix_collisions_area`,
`ix_collisions_severity`, `ix_collisions_cell`, `ix_collisions_occurred`.
Owner feature: `docs/features/14-admin-panel.md` (read-only in the app).

### `vehicles`

| Column | Type | Null | Notes |
|---|---|---|---|
| `id` | int | no | PK |
| `collision_id` | int | no | FK, cascade |
| `vehicle_type` | text | no | `car` \| `motorcycle` \| `hgv` \| `bus` \| `bicycle` \| `pedestrian` \| `other` |
| `driver_age_band` | text | yes | same bands as driver profile |
| `driver_sex` | text | yes | `m` \| `f` \| `unknown` |
| `manoeuvre` | text | yes | free enum (`going_ahead`, `turning_left`, …) |
| `created_at` | text | no | UTC |

Index: `ix_vehicles_collision`.

### `casualties`

| Column | Type | Null | Notes |
|---|---|---|---|
| `id` | int | no | PK |
| `collision_id` | int | no | FK, cascade |
| `casualty_class` | text | no | `driver` \| `passenger` \| `pedestrian` \| `cyclist` |
| `casualty_type` | text | yes | detailed STATS19 type code |
| `age_band` | text | yes | bands |
| `sex` | text | yes | `m` \| `f` \| `unknown` |
| `injury_severity` | text | no | `slight` \| `serious` \| `fatal` |
| `created_at` | text | no | UTC |

Index: `ix_casualties_collision`.

### `hotspots`

| Column | Type | Null | Notes |
|---|---|---|---|
| `id` | int | no | PK |
| `cell_id` | text | no | hex cell key |
| `period_year` | int | no | 2021..2025 |
| `area_id` | int | yes | FK `areas.id` |
| `center_lat` / `center_lng` | real | no | cell centroid |
| `boundary_geojson` | text | yes | polygon ring JSON |
| `collision_count` | int | no | collisions in the cell |
| `ksi_count` | int | no | KSI collisions in the cell |
| `risk_index` | real | no | 0..100, severity-weighted |
| `rank` | int | yes | 1 = worst in the period |
| `top_hour` | int | yes | 0..23 |
| `top_day` | int | yes | 1..7 |
| `top_condition_en` / `top_condition_ar` | text | yes | e.g. `wet road`, `طريق مبلل` |
| `trend_delta` | real | yes | risk change vs previous year (−100..100) |
| `updated_at` | text | no | UTC |

Indexes: `ux_hotspots_cell_period` (unique `cell_id, period_year`), `ix_hotspots_risk`.

### `predictions`

| Column | Type | Null | Notes |
|---|---|---|---|
| `id` | int | no | PK |
| `user_id` | int | yes | FK `users.id` (null = guest) |
| `area_id` | int | yes | FK `areas.id` |
| `requested_at` | text | no | UTC |
| `input_json` | text | no | validated request payload |
| `ksi_probability` | real | no | 0..1 |
| `risk_band` | text | no | `safe` \| `caution` \| `danger` |
| `top_factors_json` | text | no | `[{feature, contribution, direction}]` |
| `model_version` | text | no | e.g. `2026.12.1` |
| `source` | text | no | `model` \| `fallback` |

Indexes: `ix_predictions_requested`, `ix_predictions_user`.

### `trips`

| Column | Type | Null | Notes |
|---|---|---|---|
| `id` | int | no | PK |
| `user_id` | int | no | FK, cascade |
| `status` | text | no | `planned` \| `active` \| `completed` \| `cancelled` |
| `transport_mode` | text | no | same enum |
| `started_at` / `ended_at` | text | yes | UTC |
| `origin_area_id` / `dest_area_id` | int | yes | FK `areas.id` |
| `distance_km` | real | yes | |
| `risk_score` | real | yes | 0..100 |
| `risk_band` | text | yes | `safe` \| `caution` \| `danger` |
| `alerts_count` | int | no | default 0 |
| `hotspots_passed` | int | no | default 0 |
| `created_at` / `updated_at` | text | no | UTC |

Indexes: `ix_trips_user_status`, `ix_trips_started`.

State machine: `planned → active → completed`, and `planned|active → cancelled`. No other transition.

### `trip_routes`

| Column | Type | Null | Notes |
|---|---|---|---|
| `id` | int | no | PK |
| `trip_id` | int | no | FK, cascade |
| `label` | text | no | `safest` \| `alternative` |
| `risk_score` | real | no | 0..100 |
| `risk_band` | text | no | |
| `duration_min` | int | yes | |
| `distance_km` | real | yes | |
| `geometry_geojson` | text | yes | polyline as GeoJSON |
| `hotspots_json` | text | yes | cells the route crosses |
| `created_at` | text | no | UTC |

Index: `ix_trip_routes_trip`.

### `saved_places`

| Column | Type | Null | Notes |
|---|---|---|---|
| `id` | int | no | PK |
| `user_id` | int | no | FK, cascade |
| `label` | text | no | user text, 1..80 |
| `area_id` | int | yes | FK |
| `lat` / `lng` | real | no | |
| `created_at` | text | no | UTC |

Index: `ux_saved_places_user_label` (unique `user_id, label`).

### `alerts`

| Column | Type | Null | Notes |
|---|---|---|---|
| `id` | int | no | PK |
| `user_id` | int | no | FK, cascade |
| `kind` | text | no | `weather` \| `hotspot` \| `trip` \| `system` |
| `title_en` / `title_ar` | text | no | bilingual |
| `body_en` / `body_ar` | text | no | bilingual |
| `is_read` | bool | no | 0 |
| `collision_id` / `cell_id` | int/text | yes | optional anchors |
| `created_at` | text | no | UTC |

Indexes: `ix_alerts_user_read`, `ix_alerts_created`.
State machine: `unread → read` (one way).

### `reports`

| Column | Type | Null | Notes |
|---|---|---|---|
| `id` | int | no | PK |
| `scope` | text | no | `weekly` \| `area` |
| `user_id` | int | yes | FK |
| `area_id` | int | yes | FK |
| `period_start` / `period_end` | text | no | UTC dates |
| `payload_json` | text | no | precomputed aggregates |
| `created_at` | text | no | UTC |

Index: `ix_reports_scope_period`.

### `ai_usage`

| Column | Type | Null | Notes |
|---|---|---|---|
| `id` | int | no | PK |
| `user_id` | int | yes | FK |
| `purpose` | text | no | `explanation` \| `admin_assistant` |
| `prompt_hash` | text | no | sha256, never the prompt |
| `model` | text | no | `openrouter/free` |
| `prompt_tokens` / `completion_tokens` | int | yes | from the provider |
| `latency_ms` | int | yes | |
| `status` | text | no | `ok` \| `error` \| `rate_limited` \| `budget_exceeded` |
| `error_code` | text | yes | typed code |
| `created_at` | text | no | UTC |

Indexes: `ix_ai_usage_created`, `ix_ai_usage_purpose`.
No prompt or response text is stored — only the hash.

### `model_versions`

| Column | Type | Null | Notes |
|---|---|---|---|
| `id` | int | no | PK |
| `version` | text | no | unique, `YYYY.MM.N` |
| `trained_at` | text | no | UTC |
| `years_json` | text | no | e.g. `{"train":[2021,2024],"test":2025}` |
| `threshold` | real | no | decision threshold for KSI |
| `metrics_json` | text | no | recall, precision, f1, pr_auc, confusion |
| `features_json` | text | no | ordered feature list + weights |
| `artifact_path` | text | no | relative path under `backend/models/` |
| `checksum` | text | no | sha256 of the artifact |
| `is_active` | bool | no | exactly one active row |
| `notes` | text | yes | |
| `created_at` | text | no | UTC |

Invariant: at most one `is_active = 1` (enforced in the service, asserted in tests).

### `admin_audit`

| Column | Type | Null | Notes |
|---|---|---|---|
| `id` | int | no | PK |
| `actor_user_id` | int | yes | FK `users.id` |
| `action` | text | no | `create` \| `update` \| `deactivate` \| `activate_model` \| `seed_reset` \| `login` |
| `entity` | text | no | table/entity name |
| `entity_id` | text | yes | |
| `detail_json` | text | yes | redacted diff, never secrets |
| `created_at` | text | no | UTC |

Index: `ix_audit_created`.

### `settings`

| Column | Type | Null | Notes |
|---|---|---|---|
| `key` | text | no | PK |
| `value_json` | text | no | |
| `updated_at` | text | no | UTC |

Known keys: `default_locale`, `demo_city`, `ai_enabled`, `predict_rate_limit_per_hour`,
`ai_rate_limit_per_hour`, `ai_daily_token_budget`, `hotspots_last_built_at`.

## State machines

| Entity | States | Allowed transitions |
|---|---|---|
| `trips.status` | planned → active → completed | plus `planned→cancelled`, `active→cancelled` |
| `alerts.is_read` | 0 → 1 | one way |
| `model_versions.is_active` | 0 ↔ 1 | activating one deactivates the others (single transaction) |
| `users.is_active` | 1 → 0 → 1 | admin only, audited |

## Seed data (deterministic, idempotent)

`python -m flask --app run.py seed [--reset]` creates:

| Entity | Count |
|---|---|
| users | 1 admin + 3 drivers (+ profiles) |
| areas | 12 (London / Manchester / Birmingham districts) |
| collisions | 2,000 sampled deterministically from a fixed generator seed |
| vehicles / casualties | 1–2 per collision |
| hotspots | one row per cell per year from the seeded collisions (~1,400 cell-year rows, 2021–2025) |
| predictions | 25 demo rows across bands |
| trips / trip_routes | 8 trips, 2 routes each |
| alerts | 6 (weather + hotspot + trip) |
| saved_places | 6 (two per driver) |
| model_versions | 3 (1 active) |
| settings | all known keys |

`seed --reset` deletes and recreates all of the above; it never touches uploaded files.

Related: #4
