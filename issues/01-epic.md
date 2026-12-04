# feat: SafeRoute — know the risk before you go

## Context / why

SafeRoute turns UK STATS19 open data into a usable mobile answer: *if a collision happens here, in
these conditions, how severe would it be?* — plus a severity-weighted hotspot map and a back-office
that keeps the data and the model trustworthy.

Full spec: `INTAKE.md`, `docs/00-overview.md`, `docs/05-data-model.md`, `docs/06-api-reference.md`,
`docs/features/`.

## Goal

Ship a demoable Flutter app (26 screens, EN + AR) on a Flask + SQLite backend with a local ML
artifact, an optional OpenRouter explanation layer, and a Jinja admin panel — CI green, coverage ≥ 50%.

## Scope

- In: everything in `docs/07-roadmap.md` M0–M13.
- Out: iOS/web builds, push notifications, live traffic, payments, retraining from the admin UI.

## Acceptance criteria

1. All 16 child issues closed, each via its own reviewed PR.
2. `docs/status.md` shows every feature ✅.
3. A clean clone runs the demo from `docs/demo-script.md` alone.
4. Both CI workflows green; coverage ≥ 50% per side.
5. EN + AR verified on all 26 screens.

## Child issues

- [ ] #2 — scaffold the Flask app factory, config, errors and health
- [ ] #3 — scaffold the Flutter app shell, router, theme, l10n and Dio
- [ ] #4 — schema, migrations, deterministic seed and the model registry
- [ ] #5 — register, login, refresh, me and guest mode
- [ ] #6 — local severity model, artifact loader, /predict and /ai/explain
- [ ] #7 — GeoJSON layer, cell detail, timeline and areas API
- [ ] #8 — home map, search, place details and map filter
- [ ] #9 — check a trip, result and best time to leave
- [ ] #10 — safest route, share, drive mode, trip summary and alerts
- [ ] #11 — onboarding, permissions, profile, settings, saved places and SOS
- [ ] #12 — area comparison, weekly report, area report and content pages
- [ ] #13 — login, shell and dashboard
- [ ] #14 — collisions, hotspots, model insights, areas, users, audit, settings, seed
- [ ] #15 — RTL sweep, offline cache and error states
- [ ] #16 — coverage ≥ 50%, docs sync, demo script and smoke test

## Test plan

Per child issue. Final gate: smoke script + demo rehearsal + CI.

## Documentation to update

All `docs/` pages as each child lands; final `status.md` + `changelog.md`.

## References

- `INTAKE.md`, `docs/00-overview.md`, `docs/07-roadmap.md`, `docs/issues.md`
