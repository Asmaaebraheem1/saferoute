# 03 — Home map, hotspot layer, map filter

## Purpose

The map is the home screen: it shows where risk concentrates, in three colours, and lets the user
narrow it by transport, time of day and severity.

## UI (Flutter)

| Screen | Elements |
|---|---|
| `HomePage` | full-screen real OpenStreetMap map (`flutter_map`) with cells at their real coordinates, search box, "show route" pill, area card (danger around you), check button, filter chip, alerts bell, saved/route shortcuts |
| `MapFilterPage` | transport (car/motorcycle/bicycle/walking), time (any/night/rain), serious-only switch, apply |

Rules: validation errors appear under the field, never as a toast; empty/loading/error states are
explicit; every string is an ARB key.

## Screen logic (BLoC)

`MapBloc(repository, preferences)`
- Events: `MapStarted`, `MapYearChanged(year)`, `MapAreaFiltered(areaId)`, `MapCellSelected(cellId)`
- States: `MapStatus` + `cells`, `areas`, `filter` (`MapFilter`), `year`, `areaId`, `selectedCellId`
- Filter: the filter screen saves its choices (`Preferences.saveFilter`: `mode`, `when`, `serious`);
  every `MapStarted` reads them and keeps the cells matching `MapFilter.matches` (serious = cell has
  KSI casualties; night = `top_hour` 19:00-05:59; rain = `top_condition` wet/rain/snow/fog/ice/poor).
  Returning from the filter screen re-dispatches `MapStarted`, so "Apply" visibly changes the map.
- Transport mode: hotspots carry no per-mode split, so the filter's `mode` is stored and becomes the
  default transport mode for trip checks (`CheckTripPage`), not a map filter.
- Cache: hotspots in the local DB (`hotspots_synced_at` meta); cached cells render when offline
- API locale: `ApiClient` sends `X-Locale` (saved app locale) with every request, so `/hotspots` and
  `/areas` return Arabic/English names and `top_condition`; `conditionLabel` localizes cached
  English condition strings too.
- "Your area right now" card: focus priority is the tapped cell → explicit area filter → the
  signed-in user's saved `home_area_id` (persisted in `Preferences`, from `/auth/me`) → the area of
  the worst filtered cell → first area. The card shows the area name, the focused cell's band
  (or the area's `worst_risk_index` when no cell matches the filter), and the localized condition
  (or the area's `dangerous_cells` count); tapping it opens the focused place. Changing the map
  filter or tapping a marker updates it.
- Map widget (`core/widgets/risk_map.dart`): OSM tiles (`tile.openstreetmap.org`, offline/placeholder
  background in widget tests), markers by band at real lat/lng, polylines for routes, and the
  "show route" button draws `ServiceLocator.lastRoute` (the last planned route) on the home map.

## Backend logic

| GET | `/hotspots?year=&bbox=&min_risk=&limit=` | public | GeoJSON cells |
| GET | `/hotspots/{cell_id}` | public | detail |
| GET | `/areas` | public | area names for the card |

Band mapping: `risk_index >= 65` danger, `>= 35` caution, else safe (thresholds exposed in `/meta`).

## Data

`hotspots`, `collisions` (aggregates), `areas`; app cache `cache_hotspots`, `cache_areas`.

## Acceptance criteria

1. Home shows cells at their real coordinates for the seeded year, coloured by band.
2. Applying a filter changes which cells are shown (and re-fits the camera to them); the choice
   survives a restart.
3. The "show route" button draws the last planned route's geometry; with no plan it opens
   `/check`.
4. The "your area right now" card shows live area/spot data (localized condition, band, area name)
   and changes when the user taps a marker, switches area or changes the filter.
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
