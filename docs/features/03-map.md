# 03 — Home map, hotspot layer, map filter

## Purpose

The map is the home screen: it shows where risk concentrates, in three colours, and lets the user
narrow it by transport, time of day and severity.

## UI (Flutter)

| Screen | Elements |
|---|---|
| `HomePage` | full-screen map, search box, area card (danger around you), check button, filter chip, alerts bell, saved/route shortcuts |
| `MapFilterSheet` | transport (car/motorcycle/bicycle/walking), time (any/night/rain), serious-only switch, apply |

Rules: validation errors appear under the field, never as a toast; empty/loading/error states are
explicit; every string is an ARB key.

## Screen logic (BLoC)

`MapBloc`
- Events: `MapStarted`, `RegionChanged(bbox)`, `FilterChanged(filter)`, `CellTapped(cellId)`
- States: `MapLoading`, `MapReady(cells, filter)`, `MapEmpty`, `MapFailure(message)`
- Cache: hotspots per (year, filter) in `cache_hotspots`; render cached cells immediately, refresh in background

## Backend logic

| GET | `/hotspots?year=&bbox=&min_risk=&limit=` | public | GeoJSON cells |
| GET | `/hotspots/{cell_id}` | public | detail |
| GET | `/areas` | public | area names for the card |

Band mapping: `risk_index >= 65` danger, `>= 35` caution, else safe (thresholds exposed in `/meta`).

## Data

`hotspots`, `collisions` (aggregates), `areas`; app cache `cache_hotspots`, `cache_areas`.

## Acceptance criteria

1. Home shows cells within the visible bbox for the seeded year, coloured by band.
2. Changing the filter refetches and re-colours without losing the camera position.
3. Tapping a cell navigates to `/place/:cellId`.
4. Offline: cached cells render with a banner; the app does not crash.
5. Map is identical in AR (RTL chrome, same map orientation).

## Tests

| API | `backend/tests/api/test_hotspots.py` | bbox filter, limit, band thresholds |
| BLoC | `mobile/test/features/map/map_bloc_test.dart` | loading/ready/empty/failure + cache |
| Widget | `mobile/test/features/map/home_page_test.dart` | renders cells, opens details |

## Status

⬜ not started — issue #8

Related: #8
