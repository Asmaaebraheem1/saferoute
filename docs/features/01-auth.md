# 01 — Auth — register, login, refresh, guest

## Purpose

A driver needs an account to save places, trips, alerts and reports; a visitor must be able to use
the app without one.

## UI (Flutter)

| Screen | Elements |
|---|---|
| `SplashPage` | logo, auto-advance to onboarding/login |
| `LoginPage` | email, password, show/hide, submit, guest button, forgot link, sign-up link |
| `SignupPage` | name, email, password, terms checkbox, submit |
| `ForgotPasswordPage` | email, submit, generic confirmation |

Rules: validation errors appear under the field, never as a toast; empty/loading/error states are
explicit; every string is an ARB key.

## Screen logic (BLoC)

`AuthBloc`
- Events: `AuthStarted`, `LoginSubmitted(email, password)`, `SignupSubmitted(...)`, `GuestContinued`, `LogoutRequested`
- States: `AuthInitial`, `AuthLoading`, `AuthAuthenticated(user)`, `AuthAnonymous`, `AuthFailure(message)`
- On success: persist tokens → attach to Dio → navigate `/home`
- On `401` from any call: refresh once; on failure clear storage → `/login`

## Backend logic

| Method | Path | Auth | Purpose |
|---|---|---|---|
| POST | `/auth/register` | public | create driver + profile |
| POST | `/auth/login` | public | access + refresh + user |
| POST | `/auth/refresh` | refresh | rotate tokens |
| POST | `/auth/logout` | JWT | revoke refresh |
| GET | `/auth/me` | JWT | user + profile |
| PATCH | `/auth/me` | JWT | update profile |
| POST | `/auth/forgot-password` | public | always 204 |

Service rules: unique email (`409 conflict`), password ≥ 8 with a letter and a digit, refresh token
stored as sha256 hash, rotation revokes the previous row.

## Data

`users`, `refresh_tokens`, `driver_profiles`; audit row on admin login.

## Acceptance criteria

1. Guest can browse the map, check a trip and read a result without a token.
2. Register returns `201` + tokens; the app lands on `/permissions`.
3. Wrong password returns `401 invalid_credentials` and a field-level message.
4. Expired access token → one refresh → the original request succeeds.
5. Logout revokes the refresh token; replaying it returns `401 token_revoked`.
6. All four screens render in EN and AR with RTL.

## Tests

| Type | File | Covers |
|---|---|---|
| Unit | `backend/tests/unit/test_auth_service.py` | password rules, hashing, rotation |
| API | `backend/tests/api/test_auth.py` | register/login/refresh/logout/me, error codes |
| BLoC | `mobile/test/features/auth/auth_bloc_test.dart` | success + failure + guest |
| Widget | `mobile/test/features/auth/login_page_test.dart` | loading/error states, RTL |

## Status

⬜ not started — issue #5

Related: #5
