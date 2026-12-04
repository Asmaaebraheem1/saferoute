# 08 — Safest route, compare areas, share trip

## Purpose

Drivers choose between routes; the app scores each route by the model and the hotspots it crosses,
and lets the user compare two areas or share the plan.

## UI (Flutter)

| Screen | Elements |
|---|---|
| `RoutePage` | map with 2 polylines, route cards (risk band, minutes, km, hotspots crossed), choose, share, start drive |
| `ComparePage` | two area pickers, car/walking tabs, side-by-side risk + KSI rate |
| `ShareTripPage` | contacts list, message preview, share sheet |

Rules: validation errors appear under the field, never as a toast; empty/loading/error states are
explicit; every string is an ARB key.

## Screen logic (BLoC)

`RouteBloc`
- Events: `PlanRequested(origin, destination, when, mode)`, `RouteSelected(label)`, `ShareRequested`
- States: `RouteLoading`, `RouteReady(routes)`, `RouteFailure`
- `CompareBloc` mirrors it for two areas; `ShareBloc` builds the message locally and opens the share sheet

## Backend logic

| POST | `/trips/plan` | JWT optional | two routes with risk |
| POST | `/trips` | JWT | persist the chosen trip |
| GET | `/areas/compare?a=&b=&mode=` | public | area comparison |

Route generation is deterministic from the seeded graph (contract is provider-ready). Risk per route =
max cell risk on the path + mean of the top 3 cells, banded with the same thresholds.

## Data

`trip_routes`, `trips`, `hotspots`, `areas`.

## Acceptance criteria

1. Two routes are always returned, labelled `safest` and `alternative`.
2. The safest label matches the lower `risk_score` (server-side guarantee, asserted in tests).
3. Choosing a route creates a `planned` trip only for authenticated users.
4. Compare shows a winner and the delta in percentage points.
5. Share opens the native sheet with the localized message.

## Tests

| Unit | `backend/tests/unit/test_routes.py` | scoring, safest guarantee |
| API | `backend/tests/api/test_trips.py` | plan/start/patch/history, ownership 404 |
| Widget | `mobile/test/features/route/route_page_test.dart` | two cards, selection |

## Status

⬜ not started — issue #10

Related: #10
