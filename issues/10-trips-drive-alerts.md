# feat(trips): safest route, share, drive mode, trip summary and alerts

## Context / why

Drivers need route choice, live proximity warnings and a trip record.

## Goal

A driver plans two routes, starts a drive, gets hotspot alerts, ends the trip and sees the summary and
alert history.

## Scope

- In: `/trips/plan`, trips CRUD + summary, alerts API + UI, drive mode with proximity polling, share sheet
- Out: turn-by-turn navigation, background service, push notifications

## Acceptance criteria

1. `/trips/plan` always returns two routes and a server-guaranteed safest pick.
2. Starting a trip sets `active`; ending sets `completed` (invalid transitions → 409).
3. One alert per hotspot cell per trip; mute suppresses sound only.
4. Ownership: another user's trip → 404.
5. Share opens the native sheet with a localized message.

## Tasks

- [ ] `modules/trips/` (repo, service, routes, sos)
- [ ] `modules/alerts/` (repo, service, routes)
- [ ] Flutter `route`, `drive`, `trip_summary`, `alerts`, `share` features
- [ ] location polling + notifications plumbing
- [ ] tests: transitions, ownership, proximity, alerts

## Affected areas

backend, mobile

## Test plan

- Unit: trip state machine, route scoring
- API: plan/start/patch/summary, alerts, sos
- BLoC: drive proximity once, alerts read/unread
- Manual: emulator drive simulation

## Documentation to update

- `docs/features/08-route.md`, `docs/features/09-drive.md`, `docs/06-api-reference.md`

## References

- Feature pages: 08, 09. Part of #1
- Branch: `dev/10-<slug>`
