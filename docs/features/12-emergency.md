# 12 — Emergency SOS

## Purpose

In an emergency the user needs one obvious action: show the location, dial, and tell chosen contacts
where they are.

## UI (Flutter)

| Screen | Elements |
|---|---|
| `EmergencyPage` | big SOS button, coordinates + nearest area, contact chips, call 999 / call 112, share location |

Rules: validation errors appear under the field, never as a toast; empty/loading/error states are
explicit; every string is an ARB key.

## Screen logic (BLoC)

`EmergencyBloc`
- Events: `SosPressed`, `ContactToggled(id)`, `ShareLocationTapped`
- States: `EmergencyReady(location, area)`, `SosSent(alertId)`, `EmergencyFailure`
- Pressing SOS: POST `/sos`, then open the dialer; share opens the native sheet

## Backend logic

| POST | `/sos` | JWT optional | record event, return dial numbers + message |

No call is placed automatically. The endpoint writes a `system` alert so the event is auditable.

## Data

`alerts`, `admin_audit` (when authenticated), `areas` (nearest name).

## Acceptance criteria

1. SOS records exactly one alert per press.
2. Dialer opens with 999; 112 available as a secondary action.
3. Without location permission the page explains how to enable it instead of failing silently.
4. Guest can use SOS (no token required) and still gets the dial numbers.
5. Copy is explicit that the app does not call emergency services itself.

## Tests

| API | `backend/tests/api/test_sos.py` | guest + auth, alert created, dial payload |
| Widget | `mobile/test/features/emergency/emergency_page_test.dart` | permission denied, dial intent |

## Status

⬜ not started — issue #11

Related: #11
