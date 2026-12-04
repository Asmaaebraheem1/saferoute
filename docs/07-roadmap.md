# 07 — Roadmap

Order of work = order of GitHub issues (`docs/issues.md`). One milestone = one or more issues; one
issue = one branch = one PR. Every milestone is demoable on its own.

| Milestone | Issues | Definition of done |
|---|---|---|
| **M0 — Foundation** | #2 backend scaffold · #3 mobile scaffold | `GET /health` green; app boots to Splash in EN/AR; both test suites run |
| **M1 — Data** | #4 schema, migrations, seed, model registry | `db upgrade` + `seed --reset` create every table + demo rows |
| **M2 — Auth** | #5 register/login/refresh/me + guest | tokens in secure storage, refresh-once, guest path works |
| **M3 — ML runtime** | #6 model loader + `/predict` + `/predict/best-time` + `/ai/explain` | artifact loaded, deterministic output, explanation falls back cleanly |
| **M4 — Map data** | #7 hotspots GeoJSON + `/hotspots` + areas | map paints cells; place details has numbers |
| **M5 — Core journeys** | #8 home map + search + place details + map filter | browse a city end-to-end as a guest |
| **M6 — Predict journey** | #9 check trip → result → best time | band + reasons + tip in EN and AR |
| **M7 — Routes & driving** | #10 safest route, share, drive mode, trip summary, alerts | plan → drive → summary → alert history |
| **M8 — Account** | #11 onboarding, permissions, profile, settings, saved, SOS | new user completes the full setup flow |
| **M9 — Insights** | #12 compare areas, weekly report, area report, how it works, about data | reports show seeded aggregates |
| **M10 — Admin core** | #13 admin login, shell, dashboard | login + KPIs from seeded data |
| **M11 — Admin domain** | #14 collisions, hotspots, model insights, areas, users, audit, settings, seed | every table manageable, model metrics visible |
| **M12 — Quality** | #15 i18n/RTL sweep + offline cache + error states | no hardcoded string, RTL verified per screen |
| **M13 — Hardening** | #16 coverage ≥ 50% both sides, docs sync, demo script, smoke | CI green, clean clone → demo in 10 min |

## State (2026-12-03)

Every milestone M0–M11 is **written and merged into this tree**; backend side is executed and tested
here (100 tests, 90 % coverage), mobile side is written but never compiled (no Flutter SDK on the
authoring machine). M12/M13 are done in code and pending the owner's first CI run.

| Milestone | Code | Verified here |
|---|---|---|
| M0–M2 | done | `db upgrade` + `seed` + auth tests |
| M3–M4 | done | `/predict` `source=model`, hotspot rebuild, contract test |
| M5–M9 | done | API tests + live smoke (17 checks) |
| M10–M11 | done | 13 admin pages rendered live, CSRF + seed guard tested |
| M12 | done | EN/AR key parity test, offline cache + `cachedAt` stamp |
| M13 | partial | coverage 90 % (backend), Flutter analyze/test pending owner |

## Order rules

1. Data before features; auth before ownership; domain before AI text.
2. The ML runtime (#6) comes before any screen that shows a number.
3. The admin panel comes **after** the public read paths — it reuses their services.
4. No milestone ships with a red test suite or a stale `docs/`.

## Delivery plan under "no build here"

The owner builds on their own machine. This repository is delivered as **code + docs + CI**:

| Step | Where | Command |
|---|---|---|
| Create repo, labels, issues | owner machine | `scripts\gh-setup.cmd` |
| Backend env | owner machine | `cd backend` → `py -3.15 -m venv .venv` → `.venv\Scripts\activate` → `pip install -r requirements.txt -r requirements-dev.txt` |
| Train / refresh the model | owner machine | `cd ml` → `pip install -r requirements-ml.txt` → `python train_severity.py` |
| Hotspots | owner machine | `python build_hotspots.py` |
| Run | owner machine | `python run.py` |
| App | owner machine | `cd mobile` → `flutter pub get` → `flutter run --dart-define=API_BASE_URL=http://10.0.2.2:5000/api/v1` |

## Risks

| Risk | Mitigation |
|---|---|
| No Flutter SDK where the code was written | widget/BLoC tests included; `flutter analyze` runs first in CI; UI contract taken from the 26 extracted screens |
| Model artifact missing on a fresh clone | demo artifact committed + rules fallback + `503` state in the app |
| STATS19 licence / size | raw CSVs git-ignored; loader accepts a local folder; demo sample is generated deterministically |
| Scope (26 screens × 2 languages) | milestones M5–M9 each demoable; screens reuse a shared widget kit |
| OpenRouter flakiness | template fallback, cache by prompt hash, budget + rate limit, tests mock the provider |
| Single-process rate limiting | documented limitation; Redis is forbidden by the stack rules |

Related: #1
