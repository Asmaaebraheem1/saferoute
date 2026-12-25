# 06 — API reference

Base: `/api/v1` — JSON only, UTF-8. Swagger UI: `/api/`. Versioned prefix; breaking changes require
a new version. Every endpoint is implemented in `backend/app/modules/<feature>/routes.py` through a
service and a repository — never SQL in a route.

## Auth

| Surface | Scheme |
|---|---|
| `/api/v1` | `Authorization: Bearer <access>` (JWT); refresh with `Authorization: Bearer <refresh>` on `/auth/refresh` |
| `/admin` | signed-cookie session + CSRF (Flask-WTF) — **not** this API |

The API ignores cookies. Public endpoints work without a token; `JWT optional` endpoints attach the
`user_id` when a valid token is present and behave as guest otherwise.

## Envelopes

Success:

```json
{ "data": { } }
```

List:

```json
{ "data": [ ], "meta": { "page": 1, "per_page": 20, "total": 42, "pages": 3 } }
```

Error:

```json
{ "error": { "code": "validation_error", "message": "Human readable", "details": { "field": "reason" } } }
```

| Code | HTTP | When |
|---|---|---|
| `validation_error` | 422 | field-level failure |
| `invalid_credentials` | 401 | wrong email/password |
| `token_expired` | 401 | expired or malformed JWT |
| `token_revoked` | 401 | refresh token revoked |
| `forbidden` | 403 | role/permission |
| `not_found` | 404 | missing or not owned |
| `conflict` | 409 | duplicate email/label, invalid state transition |
| `rate_limited` | 429 | per-identity limit hit |
| `model_unavailable` | 503 | no active ML artifact |
| `ai_unavailable` | 503 | provider down, no fallback text available |
| `internal_error` | 500 | unexpected (never leaks a traceback) |

## System

| Method | Path | Auth | Purpose |
|---|---|---|---|
| GET | `/health` | public | `status`, `db`, `model{loaded,version}`, `version` |
| GET | `/meta` | public | enums + limits the app needs to render forms |

`GET /meta` → `data`:

```json
{
  "app": { "name": "SafeRoute", "version": "1.0.0", "languages": ["en", "ar"], "demo_city": "London" },
  "enums": {
    "transport_modes": ["car", "motorcycle", "bicycle", "walking"],
    "age_bands": ["16-24", "25-34", "35-44", "45-54", "55-64", "65+"],
    "severities": ["slight", "serious", "fatal"],
    "risk_bands": ["safe", "caution", "danger"],
    "light_conditions": ["daylight", "dark_lit", "dark_unlit"],
    "weather_conditions": ["fine", "rain", "snow", "fog", "wind", "other"],
    "road_surface_conditions": ["dry", "wet", "snow", "flood", "other"],
    "road_types": ["single_carriageway", "dual_carriageway", "roundabout", "one_way"],
    "junction_details": ["not_at_junction", "roundabout", "t_junction", "crossroads", "other"]
  },
  "limits": { "predict_per_hour": 60, "ai_per_hour": 20, "per_page_max": 50 }
}
```

## Auth endpoints

| Method | Path | Auth | Purpose |
|---|---|---|---|
| POST | `/auth/register` | public | create driver + profile |
| POST | `/auth/login` | public | tokens + user |
| POST | `/auth/refresh` | refresh | rotate both tokens |
| POST | `/auth/logout` | JWT | revoke the current refresh token |
| GET | `/auth/me` | JWT | user + profile |
| PATCH | `/auth/me` | JWT | display name, locale, transport mode, age band |
| POST | `/auth/forgot-password` | public | always `204` (no account enumeration) |

`POST /auth/register`

```json
{ "email": "driver@example.com", "password": "secret12345", "display_name": "Sara",
  "locale": "ar", "transport_mode": "car", "age_band": "25-34" }
```

`201`:

```json
{ "data": { "user": { "id": 4, "email": "driver@example.com", "display_name": "Sara",
  "role": "driver", "locale": "ar", "transport_mode": "car", "age_band": "25-34" },
  "access_token": "...", "refresh_token": "...", "token_type": "Bearer", "expires_in": 1800 } }
```

Rules: password ≥ 8 chars with a letter and a digit; email unique (`conflict`); locale ∈ {en, ar};
transport/age band from `/meta`.

## Areas

| Method | Path | Auth | Purpose |
|---|---|---|---|
| GET | `/areas?q=&page=&per_page=&sort=name` | public | list active areas with the same `stats` block |
| GET | `/areas/{id}?mode=` | public | area + aggregate stats |
| GET | `/areas/compare?a={id}&b={id}&mode=` | public | side-by-side risk |

`GET /areas/compare?mode=` (`mode` optional: `car`, `motorcycle`, `bicycle`, `walking`; any other
value is `422`). Without `mode` the verdict uses the all-collision KSI rate (`basis: "ksi_rate"`);
with `mode` both sides carry `mode_collisions`/`mode_ksi_rate` (collisions that injured someone
travelling that way, from `casualties.casualty_type`) and the verdict uses that rate
(`basis: "mode_ksi_rate"`, `mode: "car"`).

`GET /areas/{id}` → `data` (list items carry the same `stats` block):

```json
{ "id": 3, "code": "london-camden", "name_en": "Camden", "name_ar": "كامدن",
  "region_en": "London", "region_ar": "لندن", "lat": 51.54, "lng": -0.14,
  "stats": { "collisions": 412, "ksi_rate": 0.31,
             "night_collisions": 198, "night_ksi_rate": 0.36,
             "rain_collisions": 121, "rain_ksi_rate": 0.34,
             "dangerous_cells": 23,
             "worst_cell": "51.5:-0.14", "worst_risk_index": 87.4, "last_year": 2025 } }
```

- `night_*`: collisions in the dark (`light_conditions != daylight`).
- `rain_*`: collisions in rain/snow/fog or on a wet/snowy/flooded surface.
- `dangerous_cells`: hotspot cells of the area with `risk_index >= 35`.
- `mode`, `mode_collisions`, `mode_ksi_rate`: present when `?mode=` is given.

## Hotspots

| Method | Path | Auth | Purpose |
|---|---|---|---|
| GET | `/hotspots?year=&area_id=&min_risk=&bbox=&limit=` | public | cells for the map |
| GET | `/hotspots/{cell_id}?year=` | public | cell detail |
| GET | `/hotspots/{cell_id}/timeline` | public | risk per year |

`GET /hotspots?year=2025&limit=100` → `data` is a GeoJSON `FeatureCollection`; each feature's
`properties`:

```json
{ "cell_id": "51.507:-0.128", "risk_index": 82.6, "band": "danger",
  "collision_count": 18, "ksi_count": 6, "top_hour": 18, "area_id": 3,
  "area_name_en": "Camden", "area_name_ar": "كامدن" }
```

`meta` carries `year`, `count`, `generated_at`. `bbox` is `minLng,minLat,maxLng,maxLat`.
`limit` ≤ 500.

## Predict

| Method | Path | Auth | Purpose |
|---|---|---|---|
| POST | `/predict` | public (rate-limited) | severity for one condition set |
| GET | `/predict/best-time?lat=&lng=&date=&transport_mode=` | public | hours ranked by risk |
| GET | `/predict/history?limit=` | JWT | my last predictions |
| GET | `/predict/{prediction_id}` | JWT | one of my predictions |

`POST /predict`

```json
{ "cell_id": "51.5070:-0.1275", "lat": 51.507, "lng": -0.128, "area_id": 3,
  "day_of_week": 5, "hour": 18, "month": 12, "transport_mode": "car",
  "age_band": "25-34", "light_conditions": "dark_lit", "weather_conditions": "rain",
  "road_surface_conditions": "wet", "speed_limit": 30,
  "road_type": "single_carriageway", "junction_detail": "t_junction" }
```

- Only pre-collision fields are accepted; `extra="forbid"` → any other key is a `422`.
- `cell_id` optional; when present, `lat`/`lng` may be omitted (the cell centre is used).
- `hour` 0..23, `day_of_week` 1..7 (1=Mon), `month` 1..12, `speed_limit` 5..90 (nullable).
- Unknown enum value → `422 validation_error` with `details` naming the field.
- Response `200`:

```json
{ "data": {
  "prediction_id": 26, "cell_id": "51.5070:-0.1275", "lat": 51.507, "lng": -0.128, "area_id": 3,
  "ksi_probability": 0.41, "risk_score": 41.0, "risk_band": "caution",
  "threshold": 0.29, "model_version": "2026.12.03", "source": "model",
  "factors": [ { "feature": "weather_conditions=rain", "contribution": 0.083, "direction": "up" },
               { "feature": "light_conditions=dark_lit", "contribution": 0.061, "direction": "up" },
               { "feature": "speed_limit", "contribution": -0.021, "direction": "down" } ],
  "explanation": { "en": "Rain and darkness raise the severity ...", "ar": "المطر والظلام يرفعان ..." },
  "explanation_locale": "en", "explanation_source": "template" } }
```

- `risk_score` is `round(ksi_probability * 100, 1)`; bands: `safe < 35 ≤ caution < 65 ≤ danger`.
- `source` is `model` (artifact) or `fallback` (documented rules, used when no artifact is loaded).
  With neither artifact nor fallback the endpoint answers `503 model_unavailable`.
- `factors` is the top 4 by absolute linear contribution, `direction` in `up|down`.
- `explanation` is always present (bilingual template); `explanation_source` becomes `openrouter`
  only if `/ai/explain` produced it. The LLM never sets the numbers above.
- Predictions are persisted (`predictions` table) when the caller is authenticated or anonymous —
  anonymous rows have `user_id = null` and are only visible in the admin.
- Rate limit 60/h per user (or per IP when anonymous).

`GET /predict/best-time` → `data`: `{ "date": "2026-12-05", "hours": [ { "hour": 0, ... "risk_band": "safe" }, ... (24) ], "safest": [ ...3 ] }`.
`hours` is ordered by hour, `safest` by risk ascending.

## AI explanation

| Method | Path | Auth | Purpose |
|---|---|---|---|
| POST | `/ai/explain` | public (rate-limited) | plain-language text for a prediction |

Request: `{ "prediction_id": 12, "locale": "ar" }` or `{ "payload": { ...same as /predict... }, "locale": "en" }`.
Response `200`:

```json
{ "data": { "text": "...", "locale": "ar", "model": "openrouter/free",
            "cached": false, "fallback": false } }
```

- `fallback: true` means the template text was used (provider unavailable / no key / 429 / empty
  completion). The response is still `200`, never a 500.
- The number in the text is never invented: the prompt receives the already-computed probability and
  the factor list, and the reply is validated to contain no digits that contradict them.

## Trips

| Method | Path | Auth | Purpose |
|---|---|---|---|
| POST | `/trips/plan` | JWT optional | two routes with risk scores |
| POST | `/trips` | JWT | start a trip (status `active`) |
| PATCH | `/trips/{id}` | JWT (owner) | `completed` \| `cancelled` |
| GET | `/trips?status=&page=` | JWT | history |
| GET | `/trips/{id}` | JWT (owner) | trip + routes |
| GET | `/trips/{id}/summary` | JWT (owner) | summary card |

`POST /trips/plan` request:

```json
{ "origin": { "lat": 51.507, "lng": -0.128, "area_id": 3 },
  "destination": { "lat": 51.519, "lng": -0.102, "area_id": 5 },
  "when": "2026-12-05T18:30:00Z", "transport_mode": "car",
  "hour": 18, "day_of_week": 5, "month": 12, "age_band": "25-34",
  "road_type": "single_carriageway", "junction_detail": null, "speed_limit": 30 }
```

`hour`, `day_of_week`, `month`, `age_band`, `road_type`, `junction_detail` and `speed_limit` are
optional; when `hour` is present (or derived from `when`) the trip's conditions are scored with the
severity model and blended with the route's danger spots.

Response: `data` = `{ "routes": [ { "label": "safest", "risk_score": 26.3, "risk_band": "safe",
"hotspot_risk": 33.0, "condition_risk": 16.3, "distance_km": 6.4, "duration_min": 22,
"hotspots": ["51.507:-0.128"], "geometry": {...} }, ... ],
"condition": { "ksi_probability": 0.1631, "risk_score": 16.3, "risk_band": "safe",
"factors": [...], "conditions": {...}, "conditions_source": "forecast" },
"weights": { "hotspot": 0.6, "condition": 0.4 } }`.
`risk_score = 0.6 * hotspot_risk + 0.4 * condition_risk`; without `hour`/`when` it equals
`hotspot_risk` and `condition` is `null`. Routes are generated deterministically from the seeded
road graph (no external routing provider in v1); the contract is provider-agnostic so
OpenRouteService can replace it later.

## Saved places, alerts, reports, SOS

| Method | Path | Auth | Purpose |
|---|---|---|---|
| GET | `/saved-places` | JWT | list |
| POST | `/saved-places` | JWT | create `{label, area_id?, lat, lng}` (nearest area resolved when `area_id` is omitted) → `201` |
| DELETE | `/saved-places/{id}` | JWT (owner) | `204` |
| GET | `/alerts?unread=true&page=` | JWT | list |
| PATCH | `/alerts/{id}/read` | JWT (owner) | mark read → `204` |
| POST | `/alerts/read-all` | JWT | `204` |
| GET | `/reports/weekly?week_of=2026-12-01` | JWT | weekly aggregate |
| GET | `/reports/area/{area_id}?year=2025` | public | area report |
| POST | `/sos` | JWT optional | record a SOS event + return dial numbers |

`POST /sos` → `data`: `{ "recorded": true, "alert_id": 31, "dial": ["999", "112"],
"message_en": "...", "message_ar": "..." }`. The optional body `{ "lat": 51.5, "lng": -0.1 }`
records the device location with the alert; the Flutter SOS screen sends it once GPS is
available. v1 does not call emergency services; the app opens the
dialer and the share sheet.

`POST /saved-places` accepts `area_id` optionally: if it is omitted (or a legacy row has none)
the server picks the nearest active area from `lat`/`lng` and returns it as `area_id`. Passing
an unknown `area_id` returns `422`. `GET /saved-places` resolves `area_id` for legacy rows at
read time as well.

## Conventions

- Pagination: `page` (1-based), `per_page` (default 20, max 50); `meta` echoes totals.
- Filtering: explicit query params only; unknown params are ignored, unknown **values** → `422`.
- Sorting: `sort=name|-name|risk|-risk|created|-created`.
- All bodies validated with pydantic v2 (`extra="forbid"`).
- Dates: ISO-8601; timestamps UTC with `Z`.
- Idempotency: `POST /trips` and `/saved-places` reject duplicates with `409` rather than creating two.
- Rate limits keyed by `user_id` when authenticated, else by IP: `predict` 60/h, `ai` 20/h,
  `login` 10/min. Exceeding → `429` with `Retry-After`.

Related: #6, #7, #8, #9, #10, #11, #12
