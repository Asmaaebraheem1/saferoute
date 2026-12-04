# Issues

Index of GitHub issues. `scripts\gh-setup.cmd` creates them from `issues/`. Update this table in the
PR that closes each issue.

| # | Title | Area | Milestone | Status |
|---|---|---|---|---|
| 1 | Epic — SafeRoute | all | — | ⬜ |
| 2 | Backend scaffold: app factory, config, errors, health | backend | M0 | ⬜ |
| 3 | Mobile scaffold: theme, router, l10n, Dio, sqflite | mobile | M0 | ⬜ |
| 4 | Schema, migrations, deterministic seed, model registry | backend | M1 | ⬜ |
| 5 | Auth: register/login/refresh/me + guest mode | backend + mobile | M2 | ⬜ |
| 6 | ML runtime: artifact loader, /predict, best-time, /ai/explain | backend + ml | M3 | ⬜ |
| 7 | Hotspots + areas: GeoJSON layer, detail, timeline, compare | backend | M4 | ⬜ |
| 8 | Home map, search, place details, map filter | mobile | M5 | ⬜ |
| 9 | Check a trip, result, best time to leave | mobile | M6 | ⬜ |
| 10 | Safest route, share, drive mode, trip summary, alerts | mobile + backend | M7 | ⬜ |
| 11 | Onboarding, permissions, profile, settings, saved, SOS | mobile + backend | M8 | ⬜ |
| 12 | Compare areas, weekly report, area report, how it works | mobile + backend | M9 | ⬜ |
| 13 | Admin core: login, shell, dashboard | admin | M10 | ⬜ |
| 14 | Admin domain: collisions, hotspots, model, areas, users, audit, settings, seed | admin | M11 | ⬜ |
| 15 | i18n/RTL sweep, offline cache, error states | mobile | M12 | ⬜ |
| 16 | Hardening: coverage ≥ 50%, docs sync, demo, smoke | all | M13 | ⬜ |

Status: ⬜ not started · 🟡 in progress · ✅ merged/closed.

## Linking rules

- Branch: `dev/<n>-<slug>`
- PR body: `Closes #<n>` (child: `Part of #<epic>`)
- Issue updated with branch + PR link
- Epic #1 keeps a task list of #2–#16

Related: #1
