# feat(account): onboarding, permissions, profile, settings, saved places and SOS

## Context / why

A driver must be able to set up, tune and reuse the app: preferences, saved places and an emergency
path.

## Goal

A new user completes onboarding, sets preferences in EN/AR, saves places, edits the profile and can
trigger SOS.

## Scope

- In: onboarding 3 slides, permissions page, about-you, settings, profile, saved places (API + UI), SOS (API + UI), logout
- Out: push notifications, contact sync

## Acceptance criteria

1. Fresh install goes Splash → Onboarding → Login (skip works).
2. Denying permissions leaves the app usable and the UI says so.
3. Saved place create/delete works; duplicate label → field error.
4. Profile save persists and is reflected in `/auth/me`.
5. SOS records one alert, opens the dialer with 999/112, works for a guest.

## Tasks

- [ ] `modules/saved/` + `modules/sos`
- [ ] Flutter `onboarding`, `settings`, `profile`, `saved`, `emergency` features
- [ ] local settings + pending_actions queue
- [ ] tests: api, bloc, widgets

## Affected areas

backend, mobile

## Test plan

- API: saved duplicate/delete/ownership, sos guest
- BLoC: onboarding, saved optimistic rollback
- Widget: settings locale switch, emergency permission denied

## Documentation to update

- `docs/features/02-onboarding.md`, `docs/features/10-saved.md`, `docs/features/12-emergency.md`, `docs/features/13-settings.md`

## References

- Feature pages: 02, 10, 12, 13. Part of #1
- Branch: `dev/11-<slug>`
