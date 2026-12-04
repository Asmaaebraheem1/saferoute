# feat(data): schema, migrations, deterministic seed and the model registry

## Context / why

The app needs data before any feature can be built: 18 tables, Alembic migrations, a deterministic
seed, and the `model_versions` registry that points at the ML artifact.

## Goal

`flask db upgrade` + `flask seed --reset` produce the full documented dataset and exactly one active
model version.

## Scope

- In: all 18 tables per `docs/05-data-model.md`, Alembic with `render_as_batch`, seed module, seed-info command, demo model metadata
- Out: business services, HTTP endpoints

## Acceptance criteria

1. `db upgrade` creates every table/index/foreign key on an empty file.
2. `seed --reset` is idempotent: it yields the documented counts.
3. Exactly one `model_versions.is_active = 1`.
4. `PRAGMA foreign_keys=ON` is active on every connection (asserted in a test).
5. Seed uses `SEED_RANDOM_SEED` and produces identical rows twice.

## Tasks

- [ ] models for all 18 tables + `app/models.py` re-export surface
- [ ] Alembic initial migration
- [ ] `modules/seed/` generator for areas, collisions, vehicles, casualties, hotspots, predictions, trips, alerts
- [ ] `model_versions` rows (3, one active) + artifact checksum
- [ ] CLI: `seed`, `seed --reset`, `seed-info`
- [ ] tests: schema, seed counts, single-active model

## Affected areas

backend

## Test plan

- Integration: migrate on empty DB, seed twice
- Unit: model registry invariant, checksum
- Manual: `flask seed --reset` → `seed-info`

## Documentation to update

- `docs/05-data-model.md`, `docs/02-configuration.md`, `docs/status.md`

## References

- Feature page: `docs/features/14-admin.md` (data surface). Part of #1
- Branch: `dev/4-<slug>`
