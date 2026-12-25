# 10 — Saved places and trips

## Purpose

Drivers keep the places they care about and review past trips.

## UI (Flutter)

| Screen | Elements |
|---|---|
| `SavedPage` | two tabs (places, trips), swipe/long-press delete, empty states |

- Adding a place opens a dialog: name + area dropdown + "Use my location". The area option
  sends the area `lat`/`lng` and `area_id`; the GPS option sends the device position (the
  server resolves the nearest area). Coordinates are never hardcoded.
- The trips tab loads every page (`TripsRepository.list()` loops `per_page=50` pages) so
  trips past the first 20 are shown.
- Place subtitles show the resolved area name; when no area matches, the coordinates are
  wrapped in a Unicode LTR isolate so signs and the comma stay readable in RTL.

Rules: validation errors appear under the field, never as a toast; empty/loading/error states are
explicit; every string is an ARB key.

## Screen logic (BLoC)

`SavedBloc`
- Events: `SavedStarted`, `PlaceSaved(label, area)`, `PlaceDeleted(id)`, `TabChanged`
- States: `SavedLoading`, `SavedReady(places, trips)`, `SavedFailure`
- Optimistic delete with rollback; offline queue in `pending_actions`

## Backend logic

| GET/POST | `/saved-places` | JWT | list/create |
| DELETE | `/saved-places/{id}` | JWT | delete |
| GET | `/trips?status=completed` | JWT | trip history |

## Data

`saved_places`, `trips`; local `pending_actions` for offline retries.

## Acceptance criteria

1. Duplicate label returns `409` and is shown as a field error.
2. Delete is optimistic and rolls back on failure.
3. Guest tapping save is sent to `/login` with a reason.
4. Offline save is queued and flushed exactly once.
5. Both tabs are localized and RTL-correct.

## Tests

| API | `backend/tests/api/test_saved.py` | create/duplicate/delete, ownership |
| BLoC | `mobile/test/features/saved/saved_bloc_test.dart` | optimistic delete, rollback |

## Status

Working: places CRUD (nearest area resolved server-side) and trips history with full
pagination. Emergency contacts stay local to the SOS screen (`Preferences` `sos.contacts`),
not a backend table.



Related: #11, #8
