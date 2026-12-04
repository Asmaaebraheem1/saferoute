# 02 — Onboarding, permissions, about you

## Purpose

First-run users must understand the promise, grant location/notification permissions, and give the
two model inputs that live outside the trip form (transport mode, age band).

## UI (Flutter)

| Screen | Elements |
|---|---|
| `OnboardingPage` | 3 slides, dots, skip, start |
| `PermissionsPage` | location, notifications, demo city selector (London / Manchester / Birmingham) |
| `AboutYouPage` | transport mode chips, age band chips, continue |

Rules: validation errors appear under the field, never as a toast; empty/loading/error states are
explicit; every string is an ARB key.

## Screen logic (BLoC)

`OnboardingBloc`
- Events: `SlideChanged`, `SkipTapped`, `PermissionsAnswered(location, notifications, city)`, `ProfileSubmitted(mode, ageBand)`
- States: `initial`, `page(index)`, `submitting`, `done`
- `settings` flag `onboarding_seen` decides whether `/splash` goes to `/onboarding` or `/home`

## Backend logic

No dedicated endpoint: permissions are client-side; `PATCH /auth/me` stores transport/age band when
authenticated, otherwise kept locally and sent with each `/predict` as guest.

## Data

`driver_profiles` (mode, age band), `settings` (`demo_city`), local `settings` table (onboarding flag, city).

## Acceptance criteria

1. Fresh install: Splash → Onboarding → Login (skip allowed) → Home.
2. Denying location keeps the app usable (manual place selection); denying notifications hides the alerts toggle.
3. City selector changes the map anchor and is persisted.
4. Age band + transport mode appear in `/predict` payloads.
5. EN + AR on all three screens.

## Tests

| Unit | `mobile/test/features/onboarding/onboarding_bloc_test.dart` | slide + submit sequences |
| Widget | `mobile/test/features/onboarding/permissions_page_test.dart` | deny path, city selection |

## Status

⬜ not started — issue #11

Related: #11
