# 05 — Check a trip (conditions → predict)

## Purpose

The core journey: four questions (where from, where to, when, what you ride) plus the conditions
the app can prefill, producing one risk answer.

## UI (Flutter)

| Screen | Elements |
|---|---|
| `CheckTripPage` | origin picker (from search/map or the profile area), destination picker (areas other than the origin), when (day + hour), transport chips, conditions accordion (light, weather, surface, speed limit), continue |
| `BestTimePage` | safest-hour list from `/predict/best-time`, reminder toggle |

Rules: validation errors appear under the field, never as a toast; empty/loading/error states are
explicit; every string is an ARB key. Origin and destination are two separate fields and must be
different areas: the picker hides the other endpoint, and submitting the same point twice is
blocked with `check.same.points` instead of a request.

## Screen logic (BLoC)

`CheckTripBloc`
- Events: `CheckStarted`, `DestinationSelected(area)`, `TimeChanged`, `TransportChanged`, `ConditionsChanged`, `Submit`
- States: `CheckForm(state)`, `CheckSubmitting`, `CheckReady(prediction)`, `CheckFailure(message, field?)`
- Prefill: origin = the route's `initialAreaId` or the first seeded area; destination = the first
  area that is not the origin (never "My location" — v1 has no GPS permission); current hour/day;
  age band from the profile; weather from Open-Meteo (optional); light from sunrise/sunset; all editable

## Backend logic

| POST | `/predict` | public, rate-limited | probability + band + factors |
| GET | `/predict/best-time` | public | hours ranked |
| GET | `/meta` | public | enums + limits |

Validation: hour 0–23, day 1–7, enums from `/meta`, `extra=forbid`. Rate limit → `429` with
`Retry-After`, surfaced as a friendly message.

## Data

`predictions` (one row per call), `areas`, `hotspots` (cell context).

## Acceptance criteria

1. Guest can submit and gets a band + probability.
2. Submitting without an origin or a destination is blocked client-side with a field error, and so
   is submitting the same point for both.
3. Weather prefetch failure does not block submission (falls back to `fine`).
4. Same inputs produce identical output twice (determinism).
5. EN + AR labels for every condition option.

## Tests

| Unit | `backend/tests/unit/test_predict_service.py` | feature mapping, band edges, determinism |
| API | `backend/tests/api/test_predict.py` | happy path, validation, rate limit, model missing |
| BLoC | `mobile/test/features/check/check_trip_bloc_test.dart` | prefill, submit, failure |

## Status

⬜ not started — issue #9

Related: #9
