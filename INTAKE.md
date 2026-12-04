# INTAKE — SafeRoute

> Phase 0 output of the app-bootstrap runbook. Owner answered "build all, yoyo mode" —
> recorded here as the confirmation to proceed. Decisions taken from the owner's message of
> 2026-12-03 are marked **[owner]**; everything else is the recommended default from the runbook.

## 1. Idea (verbatim, from the owner's chat export)

> «فكرة مشروع تخرج … مش عارفه استخدم داتا سيت ايه واعمل المودل ازاى … لو موبايل او ويب …
> الفيتشر والصفحات اللى هتكون فى المشروع و ui خرافى … لازم كل حاجه تكون موجوده فى الداتا»

Final direction after the design iterations: a **mobile app** (Flutter, EN + AR) that answers one
question — *"is the place I am going to dangerous?"* — by predicting **how severe an accident
would be** there, plus a hotspot map of where accidents cluster, and a Flask + Jinja admin panel.

## 2. One-paragraph restatement

SafeRoute is a mobile road-safety assistant for the UK. It predicts the **severity** of a
hypothetical collision at a given place, time, transport mode and condition set (KSI = killed or
seriously injured vs slight), shows **severity-weighted hotspot maps** computed offline from
STATS19, compares routes by risk, warns a driver approaching a dangerous spot, and reports trips.
A back-office (Flask + Jinja) manages collisions, hotspots, areas, users, seed data, and the
**model registry** (version, metrics, threshold). The prediction comes from a locally trained
scikit-learn model loaded from a JSON artifact — never from an LLM. OpenRouter
(`openrouter/free`) is used only to turn model output into plain-language explanations and to
power an admin assistant.

## 3. The 15 questions

| # | Question | Answer |
|---|---|---|
| 1 | App name / slug | **SafeRoute** / `saferoute` (Arabic UI name: **طريق آمن**) |
| 2 | One-line pitch | Know how dangerous a place is before you go |
| 3 | Actors | Guest, registered driver, road-safety analyst (admin), admin |
| 4 | Top 5 journeys | ① check a trip → result ② browse the hotspot map ③ find the safest route ④ place details ⑤ admin manages collisions/hotspots/model |
| 5 | Platforms | **Android only** (Flutter) |
| 6 | Admin panel scope | dashboard, collisions, hotspots (+rebuild), model registry/insights, areas, users, audit log, settings, seed/reset |
| 7 | Auth | email/password + **guest browsing** (predict is public) |
| 8 | Payments | **None in v1** |
| 9 | Languages | **English + Arabic (RTL)** only |
| 10 | AI | **Local ML** for prediction; **OpenRouter `openrouter/free`** for explanations/admin assistant **[owner]** |
| 11 | Seed data | 1 admin, 3 drivers, 12 areas, 2,000 sampled collisions, ~60 hotspots, 8 trips, 6 alerts, 3 model versions |
| 12 | Uploads | filesystem `backend/app/static/uploads/` — dataset/model upload by admin only |
| 13 | Deployment | local demo: backend `127.0.0.1:5000`, emulator `10.0.2.2:5000` |
| 14 | Repo | private GitHub `saferoute`, created by the owner with `scripts\gh-setup.cmd` |
| 15 | Review mode | **yoyo until the end** **[owner]** |

## 4. Assumptions I had to make (marked, not hidden)

1. **Dataset**: STATS19 UK road-safety open data (DfT). The repo ships the loader, the feature
   contract and a **synthetic-but-deterministic demo sample** so the app runs before the real
   download. Real CSVs are never committed.
2. **Target**: binary **KSI** (fatal + serious) vs slight, matching the design documents, with
   `severity_adjustment` support for the 2023 recording change.
3. **Model artifact**: JSON (`backend/models/severity_ksi.json`) + `metadata.json`, produced by
   `ml/train_severity.py`. Backend inference is dependency-free Python (linear model).
   A `.joblib` path exists for tree models but is optional.
4. **Hotspots**: severity-weighted cell index (H3-like hex grid implemented in plain Python) +
   optional DBSCAN clustering; exported to `backend/data/hotspots.geojson`.
5. **OpenRouter** is optional at runtime: if `OPENROUTER_API_KEY` is empty the explanation endpoint
   degrades to the template-based text (never a 500).
6. **SOS / share trip** cannot call real emergency services or SMS in v1: they open the dialer /
   share sheet and record the event locally + in the backend. Stated in the UI.
7. No live traffic, no weather history, no contributory factors (not in the open data).

## 5. Out of scope for v1

- iOS build, web build, tablet layout.
- Real-time traffic, live police feeds, push notifications through FCM (local notifications only).
- Payments, subscriptions, ads.
- Retraining on live data; training runs offline by the owner (`ml\train_severity.py`).
- Cross-country data (UK only).

## 6. Feature list (14 features → issue map)

| # | Feature | Actor | Layers |
|---|---|---|---|
| 01 | Auth: register / login / refresh / guest | driver | API + app |
| 02 | Onboarding, permissions, about-you | driver | app |
| 03 | Home map + hotspot layer + map filter | guest | API + app |
| 04 | Search places | guest | API + app |
| 05 | Check a trip (conditions) → predict | guest | API + app |
| 06 | Result + explanation (ML + OpenRouter) | guest | API + app |
| 07 | Place details | guest | API + app |
| 08 | Safest route, compare areas, share trip | driver | API + app |
| 09 | Drive mode, trip summary, alerts | driver | app + API |
| 10 | Saved places & trips | driver | API + app |
| 11 | Best time to leave, weekly report, area report | driver | API + app |
| 12 | Emergency SOS | driver | app + API |
| 13 | Settings, profile, how it works, about the data | driver | app |
| 14 | Admin panel: dashboard, collisions, hotspots, model insights, areas, users, audit, seed | admin | backend + Jinja |

## 7. Sanity checks (runbook §B0.6)

- [x] Idea restated and accepted by the owner
- [x] ≥ 5 journeys demoable end-to-end
- [x] Every actor has a journey
- [x] Admin scope explicit
- [x] Auth + guest rules explicit
- [x] Payments explicit (none)
- [x] AI explicit (local ML + OpenRouter free)
- [x] Seed data enough to demo
- [x] Languages EN + AR
- [x] Repo name/owner confirmed (owner creates it)
- [x] Review mode confirmed (yoyo)
