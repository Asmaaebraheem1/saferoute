# Status

Current state of the project. Update in the same PR as the change.

## Milestone

**M0–M11 complete in code; M12/M13 partially verified.**

Backend, ML runtime, admin panel and the Flutter app are all written. What is *verified* versus
*author-checked* is spelled out below — no claim here is stronger than the evidence behind it.

## Verification

| Check | Result | Where |
|---|---|---|
| Backend test suite | **120 passed** | `pytest -q` (authoring env, Python 3.15) |
| Backend coverage | **90 %** (2 768 statements, 271 missed) — gate is 50 % | `pytest --cov=app` |
| Feature-contract test | pass (artifact ↔ `models/features.json`) | `tests/unit/test_feature_contract.py` |
| `db upgrade` → `seed` → `model-reload` | pass | Flask CLI, SQLite file |
| `/predict` with the committed artifact | `source=model`, calm 18.0 `safe` / risky 71.2 `danger` | manual `test_client` run |
| Ruff / Black | **clean** — `All checks passed!` / `85 files unchanged` | `ruff check .`, `black --check .` |
| Flutter `pub get` / `analyze` | **clean** — `No issues found!` (Flutter 3.50.1 / Dart 3.14) | `flutter analyze` |
| Flutter tests | **238 passed**, **78.5 %** coverage (gate 50 %) - `check_lcov.py` passes | `flutter test --coverage` |
| Android debug APK | **built** (`flutter build apk --debug`, 154 MB) | authoring machine |
| JSON / YAML / migration / docs links | parsed and cross-checked | `scripts/verify_*.py`, `scripts/check_secrets.py` |
| CI | workflows committed, first run after `scripts\gh-setup.cmd` | GitHub Actions |
| Live smoke | **SMOKE OK — 17 checks** against a running server | `scripts/smoke.py` |
| Admin pages | 13 pages + all nav links render `200` (cookie + CSRF login) | manual crawl |

> Honest note: both sides were executed here — backend against a real SQLite + live server, mobile
> through `flutter analyze`, `flutter test --coverage` and an `assembleDebug` APK build. What was
> *not* done is driving the UI on the phone (screens were not clicked through one by one).

## Features

Legend: ✅ written and (backend) covered by tests · 🟡 written, not executed here · ⬜ not started.

| Feature | Backend | Mobile | Admin | Docs | Status |
|---|---|---|---|---|---|
| 01 Auth (JWT + refresh rotation) | ✅ | ✅ | — | ✅ | ✅ |
| 02 Onboarding & profile setup | ✅ | 🟡 | — | ✅ | 🟡 |
| 03 Home map & filter | ✅ | 🟡 | — | ✅ | ✅ |
| 04 Search (areas EN/AR) | ✅ | 🟡 | — | ✅ | ✅ |
| 05 Check a trip | ✅ | 🟡 | — | ✅ | ✅ |
| 06 Result & explanation | ✅ | 🟡 | — | ✅ | ✅ |
| 07 Place details (cell + timeline) | ✅ | 🟡 | — | ✅ | ✅ |
| 08 Safest route / compare / share | ✅ | 🟡 | — | ✅ | ✅ |
| 09 Drive mode / summary / alerts | ✅ | 🟡 | — | ✅ | ✅ |
| 10 Saved places | ✅ | 🟡 | — | ✅ | ✅ |
| 11 Best time / weekly / area report | ✅ | 🟡 | — | ✅ | ✅ |
| 12 Emergency SOS | ✅ | 🟡 | — | ✅ | ✅ |
| 13 Settings / how it works / data | — | ✅ | — | ✅ | ✅ |
| 14 Admin panel (15 templates, CSRF, audit) | ✅ | — | ✅ | ✅ | ✅ |

Code volume: 72 backend modules, 34 API endpoints, ~20 admin routes, 15 Jinja templates,
70 Dart files (26 routed screens), 12 feature folders, 9 mobile test files, EN+AR strings.

## UI parity (design → app)

The 26 screens were ported from the HTML mockups and are now verified three ways:

| Check | Command | Result |
|---|---|---|
| Design tokens per screen (`Tokens.*` for every colour/radius/size in the mockup) | `python scripts/verify_ui_parity.py` | **26/26 screens at 100 %** |
| Block structure per screen, EN + AR (y-position of every card/row) | `python scripts/ui_blueprint.py --report` | **mean 0.94; 48/52 renders >= 0.90** |
| Every screen rendered at the mockup's 390x844 @2x, mocked API data | `flutter test test/design/design_surface_test.dart` | **52/52 renders**, no overflow, no exception |
| Every screen rendered on a device, EN + AR, no exceptions | `flutter test integration_test/screens_test.dart -d <device>` | **52/52 passed**, 52 screenshots |
| Side-by-side gallery for review | `python scripts/ui_gallery.py` | `design/gallery/index.html` (52 pairs) |
| Unit + widget tests | `flutter test --coverage` | **118 tests**, 67 % lines |

The block-structure score compares each app render with the mockup render at the same size and
reports how much of the vertical structure lines up (`1.00` = identical). The four renders still
below `0.90` are `best-time` (0.86 / 0.80), `drive` (0.87) and `how-it-works` (0.87, which is the
metric's ceiling for that screen — only 754 of its 844 rows survive banding).

Since issue #4 the map inside the home, route, drive and place screens is a real OpenStreetMap
(`flutter_map`) with markers at real coordinates and route polylines from the plan `geometry`,
instead of the static SVG mockup art. The design tests still render exactly (tiles are skipped in
widget tests); the parity score above was measured before that change, and the map area is now
live data rather than a pixel copy of the mockup.

The admin panel was rebuilt on AdminLTE 4 (vendored under `backend/app/static/admin/vendor/`) with
the same palette, and all 13 pages were smoke-tested.

## Known gaps

- The app runs on the emulator and was installed on the owner's phone over wireless adb; the phone
  later dropped off the network, so the final build has only been driven on the emulator.
- The port matches the mockups' structure, colours, radii, type scale and copy; sample data in the
  mockups (street names, times) is replaced by live API data, so screenshots differ in content.
- `android/` exists now (generated + committed); `ios/` still needs
  `flutter create --platforms=ios --project-name saferoute .` on a Mac.
- Flutter 3.50 deprecates `package:flutter/material.dart` in favour of `material_ui`; we stay on the
  classic import and silence that single lint, so the app still builds on Flutter >= 3.22.
- **Real-data artifact (2026.12.1).** `backend/models/severity_ksi.json` is now fitted on the DfT
  last-five-years bundle: 581,176 casualties from 2021-2025, fit 2021-23, Platt calibration 2024,
  test 2025. Test recall 0.908 at threshold 0.12, precision 0.269, PR-AUC 0.398, Brier 0.166 -
  the tree benchmarks reach PR-AUC 0.412, so the served linear scorecard is within 3.5% of them.
  The threshold is pinned with --target-recall 0.90, so the product misses 9% of KSI instead of 19%
  at the cost of flagging 74% of collisions; accuracy (0.396) is deliberately not the target here -
  the best accuracy this feature set reaches is 0.769 and it would drop recall to 0.098.
  Hotspots are still the seeded demo layer.
- Routing is a deterministic planner over the seeded graph, not a real road network; OpenRouteService
  is the documented swap.
- No real STATS19 CSVs in the repo (`/data/` is git-ignored); `ml/download_stats19.py` fetches them
  on demand and `ml/dataset.py` only reads local files.
- Push notifications (FCM), background drive mode and offline maps are out of scope for v1.
- `/ai/explain` is proven only against the mocked client; no OpenRouter key was used here.

## Next

1. Owner: `scripts\gh-setup.cmd` → repo, labels, 16 issues.
2. Owner: backend venv → `pytest --cov` → `ruff check` → `black --check`.
3. Owner: `ml\train_severity.py` on real CSVs → `flask model-reload` → compare `metadata.json`.
4. Owner: `flutter pub get` → `flutter test --coverage` → fix the first analyzer pass → run on emulator.
5. Owner: first CI run, then demo with `scripts\demo.cmd`.

Related: #1
