# 08 — Safest route, compare areas, share trip

## Purpose

Drivers choose between routes; the app scores each route by the model and the hotspots it crosses,
and lets the user compare two areas or share the plan.

## UI (Flutter)

| Screen | Elements |
|---|---|
| `RoutePage` | real street map fitted to the routes (selected geometry solid blue, other options dashed grey), endpoints card (origin and destination names), route cards (risk band, minutes, km, hotspots crossed, current-conditions risk), choose, share, start drive |
| `ComparePage` | two area pickers, car/walking tabs (each tab re-queries `/areas/compare?mode=`), cards with the mode KSI rate + count, rows for danger spots / night / rain from the real stats, verdict banner |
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
| GET | `/areas/compare?a=&b=&mode=` | public | area comparison (real stats per mode, night, rain, danger spots) |

Route generation is deterministic from the seeded graph (contract is provider-ready). Each route carries
the danger of the places it crosses and the danger of the trip's current conditions:

```
hotspot_risk   = hotspot-only score of the path (max cell risk + mean of the top 3 cells)
condition_risk = score of the model on when the trip happens (hour/day/month/transport/age) at the
                 destination coordinates, with weather/surface/light filled by the forecast when absent
risk_score     = round(min(100, 0.6 * hotspot_risk + 0.4 * condition_risk), 1)
```

When the request carries no `hour`, no condition score is computed and `risk_score == hotspot_risk`
(backward compatible). The response adds `condition` (probability, risk score, band, factors,
conditions, source) and `weights: {hotspot: 0.6, condition: 0.4}`, and every route exposes
`hotspot_risk` and `condition_risk`.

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
