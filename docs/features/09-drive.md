# 09 — Drive mode, trip summary, alerts

## Purpose

While driving, the app warns before a dangerous spot; after the trip it reports what happened;
alerts keep a history.

## UI (Flutter)

| Screen | Elements |
|---|---|
| `DrivePage` | real street map fitted to the route with the position dot advancing along the geometry, large alert banner, distance to hotspot, speed limit, mute, SOS, end trip |
| `TripSummaryPage` | arrived card, hotspots passed, alerts count, risk band, saved to history |
| `AlertsPage` | list with kind icons, unread dot, mark-all-read |

Rules: validation errors appear under the field, never as a toast; empty/loading/error states are
explicit; every string is an ARB key.

## Screen logic (BLoC)

`DriveBloc`
- Events: `DriveStarted(tripId)`, `LocationUpdated(lat, lng)`, `MuteToggled`, `SosTapped`, `DriveEnded`
- States: `DriveIdle`, `DriveTracking(distanceToNext, nextCell)`, `DriveAlert(cell)`, `DriveEnded(summary)`
- Proximity: haversine to cell centroid < `DRIVE_ALERT_RADIUS_M` (400 m), one alert per cell per trip
- `AlertsBloc`: list, mark read, unread count for the bell

## Backend logic

| POST | `/trips` | JWT | start |
| PATCH | `/trips/{id}` | JWT | complete/cancel |
| GET | `/trips/{id}/summary` | JWT | summary |
| GET `/alerts` · PATCH `/alerts/{id}/read` · POST `/alerts/read-all` | JWT | alerts |
| POST | `/sos` | JWT optional | record + dial numbers |

## Data

`trips`, `trip_routes`, `alerts`; local `settings` (mute, radius).

## Acceptance criteria

1. Approaching a hotspot within the radius triggers exactly one visual + (if allowed) audible alert.
2. Ending a trip PATCHes `completed` and shows the server summary.
3. Alert list shows read/unread and survives restart.
4. SOS records an event and opens the dialer with 999/112; the UI states no call is placed automatically.
5. Drive mode stops polling when the screen is not visible.

## Tests

| Unit | `backend/tests/unit/test_trip_service.py` | transitions, ownership |
| API | `backend/tests/api/test_alerts.py` | read/unread, read-all |
| BLoC | `mobile/test/features/drive/drive_bloc_test.dart` | proximity alert once, mute |

## Status

⬜ not started — issue #10

Related: #10
