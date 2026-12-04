# feat(admin): collisions, hotspots, model insights, areas, users, audit, settings, seed

## Context / why

The data and the model must be inspectable and controllable without touching SQL.

## Goal

Every documented admin page works: filter collisions, inspect a cell, read model metrics, edit areas,
manage users, view the audit log, change settings and reset the demo.

## Scope

- In: collisions list/detail, hotspots table, model registry + activation, areas CRUD, users, predictions, audit, settings, seed page
- Out: a model training UI, arbitrary table editor

## Acceptance criteria

1. Collision filters compose and keep pagination; detail shows vehicles and casualties.
2. Model page shows version, metrics, threshold, weights, checksum; activating a version deactivates others and writes an audit row.
3. Areas accept EN + AR names and validate uniqueness.
4. Users can be deactivated; an admin cannot deactivate themselves.
5. Seed reset requires typing `RESET` and restores documented counts.
6. Every mutating action writes `admin_audit`.

## Tasks

- [ ] pages + forms for all entities listed
- [ ] `model_versions` activation service (transactional)
- [ ] settings editor with allowlisted keys
- [ ] audit log view
- [ ] tests: every page 200, activation invariant, seed guard

## Affected areas

admin

## Test plan

- Integration: page matrix, filters, CRUD, seed guard
- Unit: model activation, settings allowlist

## Documentation to update

- `docs/features/14-admin.md`, `docs/05-data-model.md`, `docs/02-configuration.md`

## References

- Feature page: 14. Part of #1
- Branch: `dev/14-<slug>`
