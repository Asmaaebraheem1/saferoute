# 00 — Overview

## What it is

**SafeRoute** (Arabic UI name: **طريق آمن**) is an Android app that tells a driver *how dangerous a
place is before going there*. It predicts the **severity** of a hypothetical road collision at a
given place, time, transport mode and condition set, shows **where accidents cluster** on a map,
compares routes by risk, warns a driver approaching a hotspot, and reports the trips taken.
A server-rendered **admin panel** manages the data, the hotspot index and the model registry.

The product never claims to predict *whether* a collision will happen: the dataset only contains
collisions that happened. The promise is: **"if a collision happens here, in these conditions, how
serious would it be?"**

## Why it exists

Road-safety open data (STATS19) is public but unusable for a normal person: 0.5 M rows, coded
columns, no mobile view. Drivers choose routes by distance and traffic, and authorities prioritise
by gut feeling. SafeRoute turns the same open data into two usable things:

1. a single risk answer with reasons, for a specific place/time/traveller;
2. a ranked list of the worst cells on the map, for the authority.

## Actors

| Actor | Goal | Auth |
|---|---|---|
| Guest | check a trip, browse the hotspot map, read place details | none (public endpoints) |
| Driver | same + save places, trips, alerts, reports, SOS, share | JWT (access + refresh) |
| Analyst | manage collisions, hotspots, areas and see model metrics | admin cookie session |
| Admin | everything an analyst can + users, settings, seed/reset, model activation | admin cookie session |

## Main journeys (v1)

1. **Check a trip** — open app → map home → "Check a trip" → pick place, time, transport, conditions
   → Result (band + KSI % + why + one tip) → optional "best time to leave".
2. **Browse the map** — home map loads hotspot cells (color = risk band) → tap a cell → place details
   (why it is dangerous, worst time, who gets hurt).
3. **Safest route** — Search → pick destination → two routes scored by the model + hotspots →
   choose the safest → share the trip.
4. **Drive mode** — start a trip → live proximity alerts from the hotspot index → trip summary
   (hotspots passed, alerts) → saved in history.
5. **Admin** — log in → dashboard KPIs → manage collisions/hotspots/areas/users → **Model insights**
   (version, metrics, threshold, feature weights) → rebuild hotspots from the command line.

## Screens (app) — 26, from the design

| # | Screen | Journey | Key elements |
|---|---|---|---|
| 01 | Splash | entry | logo, auto → onboarding |
| 02 | Log in | auth | email, password, guest, forgot |
| 03 | Sign up | auth | name, email, password, terms → permissions |
| 04 | Forgot password | auth | email → generic confirmation |
| 05 | Home · map | map | map + hotspot cells, search box, area card, check button, filter, alerts bell |
| 06 | Search place | trip | query, results, recent |
| 07 | Check my trip | predict | destination, when, transport, conditions |
| 08 | Result | predict | band, KSI %, why (3 factors), tip, best time |
| 09 | Place details | map | risk index, worst hours, victims, alert me |
| 10 | Settings | account | language, alerts, saved, logout, about |
| 11 | Permissions | onboarding | location + notifications + demo city |
| 12 | About you | onboarding | transport mode, age band |
| 13 | Safest route | route | two routes, risk per route, choose, share |
| 14 | Drive mode | drive | proximity alert, speed limit, mute, SOS |
| 15 | Trip summary | drive | arrived, hotspots passed, alerts count |
| 16 | Saved | account | places tab, trips tab |
| 17 | Alerts | account | alert list, read/unread |
| 18 | Welcome tour | onboarding | 3 slides, skip |
| 19 | Map filter | map | transport, time of day, serious only |
| 20 | Best time to leave | predict | safest hour list, reminder |
| 21 | Compare areas | insights | two areas, car/walking |
| 22 | Weekly report | insights | trips, bands, trend |
| 23 | Emergency | account | SOS button, location, contacts |
| 24 | Share trip | route | pick people, message preview, share sheet |
| 25 | My profile | account | name, email, transport, age band |
| 26 | How it works | content | 3 steps, what it does / does not |

## Admin pages (Jinja)

| Page | Purpose |
|---|---|
| `/admin/login` | cookie session login (+ CSRF) |
| `/admin/` | dashboard: KSI rate, collisions, hotspots, predictions 24 h, model version |
| `/admin/collisions` | filterable list (year, area, severity, search) |
| `/admin/collisions/<id>` | detail: vehicles, casualties, location, prediction history |
| `/admin/hotspots` | ranked table + GeoJSON freshness + rebuild instructions |
| `/admin/model` | registry: active version, metrics, threshold, feature weights, checksum |
| `/admin/areas` | areas CRUD (bilingual names) |
| `/admin/users` | users list, role/locale, deactivate |
| `/admin/predictions` | recent predictions with inputs + band |
| `/admin/audit` | admin action log |
| `/admin/settings` | defaults: locale, demo city, AI enabled, rate limits |
| `/admin/seed` | seed / reset with confirmation |

## Scope

### v1 (demoable end-to-end)

- All 26 screens in EN + AR (RTL), one Flutter app.
- Public: map, hotspots, search, predict, explanation, place details, area report.
- Driver: auth, saved places, trips, alerts, weekly report, SOS, share.
- Admin: dashboard, collisions, hotspots, model insights, areas, users, audit, settings, seed.
- Local ML: KSI classifier artifact + hotspot GeoJSON, both produced offline by `ml/`.

### Later

- Push notifications (FCM), background drive mode, iOS build, real routing provider,
  per-road-segment risk, model retraining from the admin panel.

### Out of scope

- Live traffic, live police feed, contributory factors, non-UK data, payments.

## Languages

English + Arabic (RTL). Every user-facing string is a key in `mobile/lib/core/localization/app_localizations.dart`
(one hand-written map per language, no codegen). Database content that users read is bilingual (`*_en`, `*_ar`) — areas, alerts,
settings labels. Codes and enum values stay English.

## Payments

**None in v1.** No cards, no subscriptions, no in-app purchases. The security rules still apply:
no card data anywhere, no secrets in the app.

## AI

| Layer | What it does | Where |
|---|---|---|
| **Local ML** | KSI probability, risk band, feature contributions, hotspot risk index | `backend/models/severity_ksi.json`, `backend/data/hotspots.geojson` |
| **OpenRouter `openrouter/free`** | turns the model output into one plain sentence + an admin assistant answer | `backend/app/modules/ai/` |

The LLM never computes or overrides a number. If the key is missing or the provider fails, the app
falls back to template text (documented in `docs/features/06-result.md`).

## Success criteria for the demo

- A guest can check a trip and get a band + reasons in under 30 seconds, in EN and AR.
- The map shows hotspot cells with a risk index that matches the seeded data.
- The admin sees the same prediction and the model metrics behind it.
- `seed --reset` restores the demo state; no manual setup is needed.
- Smoke script passes: health, login, protected call, public list, predict.

Related: #1
