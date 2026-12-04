# feat(backend): scaffold the Flask app factory, config, errors and health

## Context / why

No backend exists yet. Every later issue needs a bootable app, a config contract, a single error
envelope and a health endpoint the CI and the app can poll.

## Goal

`python run.py` serves `/api/v1/health` and `/api/` (Swagger) against a SQLite database, with the
documented error envelope and startup guards.

## Scope

- In: app factory, config classes, db bootstrap, error handlers, logging, response helpers, pagination, rate limiter, health + meta endpoints, OpenAPI registration
- Out: domain modules, auth, ML

## Acceptance criteria

1. `GET /api/v1/health` returns `{status: ok, db: ok, model: {loaded: false}, version}`.
2. `GET /api/v1/meta` returns the enum contract from `docs/06-api-reference.md`.
3. Unknown route returns the error envelope with `not_found`, never HTML.
4. Booting with a non-sqlite `DATABASE_URL` exits with a clear message.
5. `ruff` + `black --check` clean; `pytest --cov` ≥ 50%.

## Tasks

- [ ] `app/__init__.py` factory + blueprints
- [ ] `core/config.py` with the documented env keys + guards
- [ ] `core/db.py`, `core/errors.py`, `core/responses.py`, `core/pagination.py`, `core/rate_limit.py`
- [ ] `modules/system/` health + meta
- [ ] `api/__init__.py` registration + OpenAPI
- [ ] `run.py` CLI skeleton
- [ ] tests: `test_health.py`, `test_errors.py`, `test_config.py`

## Affected areas

backend, chore

## Test plan

- Unit: config guards, pagination clamps
- API: health, meta, 404 envelope
- Manual: `python run.py` then open `/api/v1/health`

## Documentation to update

- `docs/04-architecture.md`, `docs/06-api-reference.md`, `docs/02-configuration.md`, `docs/status.md`

## References

- Feature page: none (foundation). Part of #1
- Branch: `dev/2-<slug>`
