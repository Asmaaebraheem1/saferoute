# feat(auth): register, login, refresh, me and guest mode

## Context / why

Accounts are required for saved places, trips, alerts, reports and SOS; guests must still use the
public prediction path.

## Goal

A driver can register, log in, refresh silently and log out; a guest can use every public endpoint
without a token.

## Scope

- In: JWT access + refresh, hashed refresh storage, rotation, profile endpoints, Flutter auth screens, session persistence, guest path
- Out: social login, password reset delivery, admin auth (issue #13)

## Acceptance criteria

1. `POST /auth/register` → 201 + tokens; duplicate email → 409.
2. `POST /auth/login` → 200; wrong password → 401 `invalid_credentials`.
3. Expired access → one refresh → original request succeeds; refresh replay → 401 `token_revoked`.
4. `PATCH /auth/me` updates name, locale, transport mode, age band.
5. Guest can call `/predict` and `/hotspots` without a token.
6. Tokens live in `flutter_secure_storage`; logout clears them.

## Tasks

- [ ] models/services/repositories for users, refresh tokens, profiles
- [ ] routes: register/login/refresh/logout/me/forgot-password
- [ ] Flutter `auth` feature (data/domain/presentation) + 4 screens
- [ ] SessionBloc + router guards
- [ ] tests: service rules, api contract, bloc, widget

## Affected areas

backend, mobile

## Test plan

- Unit: password rules, token rotation
- API: full auth matrix incl. error codes
- BLoC/Widget: login success, failure, guest
- Manual: login on emulator, kill app, reopen (still logged in)

## Documentation to update

- `docs/features/01-auth.md`, `docs/06-api-reference.md`, `docs/05-data-model.md`

## References

- Feature page: `docs/features/01-auth.md`. Part of #1
- Branch: `dev/5-<slug>`
