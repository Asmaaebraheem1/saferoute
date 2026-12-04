# 14 — Admin panel (Flask + Jinja)

## Purpose

The back-office is how the data and the model stay trustworthy: operators inspect collisions, rebuild
hotspots, activate a model version and manage users — with cookie sessions and CSRF.

## UI (Flutter)

| Screen | Elements |
|---|---|
Jinja pages under `/admin`:

| Page | Elements |
|---|---|
| `/admin/login` | email, password, CSRF, error |
| `/admin/` | KPI cards (collisions, KSI rate, hotspots, predictions 24 h), active model version |
| `/admin/collisions` | filters (year, area, severity, q), paginated table |
| `/admin/collisions/<id>` | detail, vehicles, casualties, predictions for the cell |
| `/admin/hotspots` | ranked table, freshness of the GeoJSON |
| `/admin/model` | registry, metrics, threshold, feature weights, checksum, activate |
| `/admin/areas` | CRUD bilingual names |
| `/admin/users` | list, role, locale, activate/deactivate |
| `/admin/predictions` | recent predictions with inputs + band |
| `/admin/audit` | action log |
| `/admin/settings` | locale, demo city, AI flag, limits |
| `/admin/seed` | seed / reset with confirmation |

Rules: validation errors appear under the field, never as a toast; empty/loading/error states are
explicit; every string is an ARB key.

## Screen logic (BLoC)

Server-rendered forms (POST + redirect), flash messages, `login_required` on every view,
`CSRFProtect` globally, pagination helper, `admin_audit` row on every mutating action.

## Backend logic

All reads go through the same services as the API. No JWT accepted on `/admin`; no cookie accepted on
`/api/v1`.

## Data

Every table (read/write as documented in `05-data-model.md`); `admin_audit` for changes;
`model_versions` activation is transactional (single active row).

## Acceptance criteria

1. Unauthenticated `/admin` redirects to `/admin/login`; posts without CSRF are rejected (400).
2. Dashboard KPIs match the seed.
3. Collision filters compose correctly and keep pagination.
4. Activating a model version deactivates the others and writes an audit row.
5. Seed reset requires an explicit confirmation string and restores the demo state.
6. Every page renders without JS.

## Tests

| API | `backend/tests/admin/test_admin_auth.py` | login, CSRF, redirect |
| Integration | `backend/tests/admin/test_admin_pages.py` | every page 200, filters, seed guard |
| Unit | `backend/tests/unit/test_model_registry.py` | single active version |

## Status

⬜ not started — issue #13, #14

Related: #13, #14
