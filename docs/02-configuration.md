# 02 — Configuration

All values come from `backend/.env` (never committed). `backend/.env.example` is committed with
empty or safe values. The admin can change a subset at runtime through `/admin/settings`
(table `settings`); environment variables win at boot.

## Backend

| Key | Default | Meaning |
|---|---|---|
| `FLASK_ENV` | `development` | `development` \| `testing` \| `production` |
| `SECRET_KEY` | — | Flask session signing (admin) |
| `JWT_SECRET_KEY` | — | JWT signing |
| `JWT_ACCESS_MINUTES` | `30` | access token lifetime |
| `JWT_REFRESH_DAYS` | `30` | refresh token lifetime |
| `DATABASE_URL` | `sqlite:///instance/saferoute.sqlite3` | **must** start with `sqlite:` (relative to `backend/`) |
| `HOST` | `127.0.0.1` | bind address (`0.0.0.0` for a physical phone) |
| `PORT` | `5000` | API port |
| `DEFAULT_LANGUAGE` | `ar` | default app locale for new accounts |
| `OPENROUTER_API_KEY` | empty | backend only; AI text disabled until set |
| `OPENROUTER_MODEL` | `openrouter/free` | fixed; startup guard rejects anything else |
| `OPENROUTER_BASE_URL` | `https://openrouter.ai/api/v1` | provider base |
| `AI_ENABLED` | `true` | when false, `/ai/explain` always uses the template |
| `AI_DAILY_TOKEN_BUDGET` | `200000` | per-day cap across all callers |
| `AI_RATE_LIMIT_PER_HOUR` | `20` | per identity |
| `AI_TIMEOUT_SECONDS` | `20` | HTTP timeout |
| `AI_COMPLETION_FLOOR_TOKENS` | `4096` | completion-token floor (free router) |
| `AI_REASONING_MAX_TOKENS` | `1024` | cap hidden reasoning |
| `PREDICT_RATE_LIMIT_PER_HOUR` | `60` | public predict budget |
| `LOGIN_RATE_LIMIT_PER_MINUTE` | `10` | per IP |
| `MODEL_DIR` | `models` | directory holding the ML artifact (relative to `backend/`) |
| `MODEL_ARTIFACT` | `severity_ksi.json` | active artifact filename |
| `MODEL_FALLBACK_ENABLED` | `true` | serve documented rules when no artifact is loaded |
| `MODEL_LOAD_ON_BOOT` | `true` | load the artifact in `create_app` (tests may disable it) |
| `HOTSPOTS_FILE` | `data/hotspots.geojson` | hotspot layer |
| `UPLOAD_FOLDER` | `app/static/uploads` | admin uploads |
| `MAX_CONTENT_LENGTH` | `31457280` | 30 MB request cap |
| `ADMIN_SEED_EMAIL` | `admin@saferoute.app` | seed admin |
| `ADMIN_SEED_PASSWORD` | `Admin12345` | seed only — change for real use |
| `DEMO_USER_PASSWORD` | `Driver12345` | seed drivers |
| `SEED_RANDOM_SEED` | `20261203` | makes seeding deterministic |

Startup guards (refuse to boot, clear message):

1. `DATABASE_URL` not starting with `sqlite:` → exit.
2. `OPENROUTER_MODEL != openrouter/free` → exit.
3. `MODEL_ARTIFACT` present but checksum mismatched against `metadata.json` → warn and mark model
   unavailable (do not exit; the demo must still run).
4. `JWT_SECRET_KEY`/`SECRET_KEY` empty in `production` → exit.

## Mobile (`--dart-define`)

| Define | Default | Meaning |
|---|---|---|
| `API_BASE_URL` | `http://10.0.2.2:5000/api/v1` | backend base URL (emulator) |
| `APP_ENV` | `development` | `development` \| `production` |
| `MAP_TILE_URL` | OpenStreetMap tile URL | base map tiles |
| `DRIVE_ALERT_RADIUS_M` | `400` | proximity radius for drive-mode alerts |
| `LOCATION_POLL_SECONDS` | `5` | drive-mode polling interval |
| `AI_EXPLANATIONS` | `true` | call `/ai/explain` or use local template text |

Never put `OPENROUTER_API_KEY` in a `--dart-define`: the app must not hold AI credentials.

## Runtime settings (table `settings`)

| Key | Default | Editable in admin |
|---|---|---|
| `default_locale` | `ar` | yes |
| `demo_city` | `London` | yes |
| `ai_enabled` | `true` | yes |
| `predict_rate_limit_per_hour` | `60` | yes |
| `ai_rate_limit_per_hour` | `20` | yes |
| `ai_daily_token_budget` | `200000` | yes |
| `hotspots_last_built_at` | null | read-only |

## Seeding

```cmd
cd backend
.venv\Scripts\activate
python -m flask --app run.py seed --reset
python -m flask --app run.py seed-info
```

`seed` is deterministic (`SEED_RANDOM_SEED`) and idempotent; `--reset` drops and recreates rows for
the seeded entities only. It never deletes uploaded files.

## Model files

| File | Produced by | Committed |
|---|---|---|
| `backend/models/severity_ksi.json` | `ml\train_severity.py` | yes (demo model) |
| `backend/models/metadata.json` | same run | yes |
| `backend/data/hotspots.geojson` | `ml\build_hotspots.py` | yes (demo layer) |
| raw STATS19 `*.csv` | DfT download | **no** (git-ignored) |

Replacing the model is a file swap + `python -m flask --app run.py model-activate <version>`; the
admin then shows the new version and metrics.

Related: #2, #6
