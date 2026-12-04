# 04 — Search places

## Purpose

Users must find a place by name or code and use it as a destination.

## UI (Flutter)

| Screen | Elements |
|---|---|
| `SearchPage` | query field (autofocus), results list (name, region, risk badge), recent list, empty state |

Rules: validation errors appear under the field, never as a toast; empty/loading/error states are
explicit; every string is an ARB key.

## Screen logic (BLoC)

`SearchBloc`
- Events: `QueryChanged(q)` (debounced 300 ms), `ResultTapped(area)`
- States: `SearchIdle(recent)`, `SearchLoading`, `SearchResults(list)`, `SearchEmpty`, `SearchFailure`
- Selecting a result returns the area to the caller route (check trip or route)

## Backend logic

| GET | `/areas?q=&page=&per_page=&sort=name` | public | search areas |

Query matches `name_en`, `name_ar`, `code`, `region_en`; results include `collisions` + `ksi_rate` for
the badge.

## Data

`areas`, `collisions` (aggregate); local `cache_areas` + recent searches in `settings`.

## Acceptance criteria

1. Typing 2+ characters returns matching areas.
2. Arabic query matches `name_ar`.
3. Empty result shows a clear message + suggestion to browse the map.
4. Selecting a result passes `area_id` + lat/lng to the next screen.

## Tests

| API | `backend/tests/api/test_areas.py` | search by EN/AR, pagination |
| BLoC | `mobile/test/features/search/search_bloc_test.dart` | debounce, empty, error |

## Status

⬜ not started — issue #8

Related: #8
