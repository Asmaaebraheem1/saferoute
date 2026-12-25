# 07 — Place details

## Purpose

Tapping a cell must answer: how dangerous, when, who gets hurt, and what to do about it.

## UI (Flutter)

| Screen | Elements |
|---|---|
| `PlaceDetailsPage` | real street map header centred on the cell/area (`RiskMap`, zoom 14, the cell and nearby cells marked), risk index + band, collisions/KSI counts, worst hour/day, top conditions, victim mix, trend, alert-me-here, check-a-trip-here |

Rules: validation errors appear under the field, never as a toast; empty/loading/error states are
explicit; every string is an ARB key.

## Screen logic (BLoC)

`PlaceDetailsBloc`
- Events: `PlaceStarted(cellId)`, `AlertMeTapped`, `CheckHereTapped`
- States: `PlaceLoading`, `PlaceReady(detail)`, `PlaceFailure(message)`
- Alert-me creates a hotspot alert (JWT required; guest is prompted to log in)

## Backend logic

| GET | `/hotspots/{cell_id}` | public | detail + top conditions + trend |
| GET | `/hotspots/{cell_id}/timeline` | public | risk per year |
| POST | `/alerts` | JWT | alert-me-here (hotspot alert) |

## Data

`hotspots`, `collisions`, `alerts`.

## Acceptance criteria

1. Detail numbers equal the cell's stored aggregates (no client recomputation).
2. Trend shows up/down/flat with a labelled delta.
3. Alert-me-here requires auth and shows a confirmation.
4. Works offline from cache with a stale-data note.
5. Bilingual conditions (wet road / طريق مبلل).

## Tests

| API | `backend/tests/api/test_hotspots.py` | detail, timeline, 404 |
| Widget | `mobile/test/features/place/place_details_page_test.dart` | ready/offline/error |

## Status

⬜ not started — issue #8

Related: #8
