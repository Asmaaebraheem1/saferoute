# 04 — Architecture

## Backend (Flask)

```
route / Jinja view  →  service  →  repository  →  SQLite
                          │
                          ├──→  predict engine (in-process, pure Python)
                          └──→  AI client (OpenRouter, text only)
```

- `create_app(config)` builds the app; no work at import time.
- Blueprints per module under `app/modules/<feature>/routes.py`; `/api/v1` for JSON, `/admin` for Jinja.
- Services own business rules, permissions and transactions. Repositories are the only place that
  touches SQLAlchemy. Routes do HTTP only: parse → service → envelope.
- `core/` owns config, db, errors, logging, security, rate limiting, pagination, response helpers.
- Frozen artifacts loaded once at boot: `models/severity_ksi.json`, `models/metadata.json`,
  `data/hotspots.geojson`. A reload endpoint exists for operators (`flask model-reload`), not HTTP.

### Request flow (`POST /api/v1/predict`)

1. Route validates the body with a pydantic model (`extra="forbid"`).
2. Rate limiter checks identity/IP budget.
3. `PredictService` resolves the cell/area, builds the feature vector through `backend/models/features.json`
   contract, calls `SeverityModel.predict()`.
4. Model returns probability + per-feature contributions; service maps them to risk band + factor
   keys, persists a `predictions` row, and returns the response.
5. No LLM call in this path. `/ai/explain` is a separate, optional call.

### Error contract

```json
{ "error": { "code": "snake_case", "message": "Human message", "details": {} } }
```

Handlers live in `core/errors.py`: 400/401/403/404/409/422/429/500/503. The API never returns a
traceback; the admin panel renders an HTML error page with the same status code and a request id.

### Auth split

| Surface | Auth | Storage |
|---|---|---|
| `/api/v1` | JWT access (30 min) + refresh (30 d) | refresh hash in `refresh_tokens` |
| `/admin` | signed-cookie session + CSRF | `users` row + session cookie |

The API rejects cookies; the admin rejects `Authorization` headers.

Optional-auth endpoints (`POST /trips/plan`, `/predict`, `/ai/explain`, `/sos`) go through
`app.core.security.optional_identity()`: a valid access token identifies the caller, while a
missing, expired or malformed bearer token simply means "guest" (no 401). Required-auth routes
keep `@jwt_required()` and still reject a bad token.

### Robots / CORS

The mobile app is not a browser: no CORS is needed, and `CORS` is **not** installed. Swagger UI and
the admin are same-origin.

## Mobile (Flutter)

```
widget → BLoC event → use case → repository → (Dio remote | sqflite cache)
```

```
lib/
├── main.dart              DI + runApp
├── app/                   App widget, router, theme, l10n delegates, shell
├── core/                  config, network (ApiClient), database (AppDatabase),
│                          error (AppFailure), format, widgets, location, notifications
└── features/<feature>/
    ├── data/              dto (json_serializable), remote ds (Dio), local ds (sqflite), repository impl
    ├── domain/            entities, repository contract, use cases
    └── presentation/      bloc, pages, widgets
```

- One `ApiClient` (Dio) owns base URL, headers, token attach, refresh-once retry, error mapping.
- One `AppDatabase` (sqflite) owns schema v1: `cache_areas`, `cache_hotspots`, `cache_meta`,
  `pending_actions`, `settings`. Cache only — the backend stays authoritative.
- BLoC states are explicit: `initial / loading / success / failure` (+ feature-specific variants).
- Route map is 26 screens, named after the design (`go_router`), guarded by a `SessionBloc`.
- Guest mode: no token; public endpoints only; the UI hides driver-only actions.
- EN + AR from the hand-written `AppLocalizations` delegate (no codegen); the app is RTL when locale = `ar`.

## ML flow

```
ml/ (offline, owner runs it)
  dataset loader → feature contract (backend/models/features.json) → train → export
    ├── backend/models/severity_ksi.json   (coefficients + preprocessing + threshold)
    ├── backend/models/metadata.json       (version, metrics, years, checksum)
    └── backend/data/hotspots.geojson      (severity-weighted cells)

backend (runtime, every request)
  /predict → feature vector → linear score → sigmoid → probability → band → factors
  /hotspots → GeoJSON read once at boot → filtered in memory
```

- The artifact is **pure JSON**; the runtime has no pandas/numpy/sklearn dependency.
- `model_versions` mirrors the artifact metadata so the admin can show history and activate a version.
- Missing artifact → `503 model_unavailable` for `/predict` (or `source: fallback` when the rules
  fallback is enabled in settings), and the app shows a soft "model is being updated" state.

### Trip risk (`POST /trips/plan`)

A route's danger is the sum of two different things, kept separate so the UI can explain both:

```
hotspot_risk   = danger of the places on the path (hotspot cells)
condition_risk = SeverityModel score of this trip's conditions (when, mode, age, weather, road)
                 at the destination coordinates — `PredictService.condition_preview`, no DB row
risk_score     = 0.6 * hotspot_risk + 0.4 * condition_risk
```

Location enters the model only through `lat`/`lng` for the geo lookup and forecast; it is not a
model feature (see `backend/models/features.json`). Places therefore differ by their recorded
collisions (`/areas/{id}`, `/hotspots`) and trips differ by their own conditions.

## Security

- Passwords: `werkzeug.security` PBKDF2, never logged.
- Tokens: JWT HS256 with `JWT_SECRET_KEY`; refresh token hash (sha256) stored, raw never persisted.
- Admin: CSRF on every form, autoescaping on, `|safe` banned, `login_required` on every view.
- SQL: SQLAlchemy ORM / parameterized only.
- Rate limits: in-process token bucket keyed by user/IP (documented limitation: single process).
- No secrets in the app: the OpenRouter key is backend-only; the mobile app never sees it.
- Uploads (admin only): extension allowlist, size cap, generated filenames, stored outside the code
  path, never executed.
- Logs: no prompts, no tokens, no personal data; request ids only.

## Known architectural limits (documented, accepted)

| Limit | Why it is acceptable in v1 |
|---|---|
| Single-process SQLite + in-memory rate limit | demo/local deployment; documented for scale-out |
| Deterministic generated route geometry | no external routing provider required for the demo; contract is provider-ready |
| No push notifications | local notifications + in-app alerts cover the demo |
| Linear model artifact | chosen for dependency-free inference and explainability; the `.joblib` path exists for trees |

Related: #2, #5, #6
