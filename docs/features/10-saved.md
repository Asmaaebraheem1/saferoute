# 10 — Saved places and trips

## Purpose

Drivers keep the places they care about and review past trips.

## UI (Flutter)

| Screen | Elements |
|---|---|
| `SavedPage` | two tabs (places, trips), swipe/long-press delete, empty states |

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

⬜ not started — issue #11

Related: #11
