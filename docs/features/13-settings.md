# 13 — Settings, profile, how it works, about the data

## Purpose

Account and trust screens: change language, control alerts, manage the profile, and explain plainly
what the app does and does not do.

## UI (Flutter)

| Screen | Elements |
|---|---|
| `SettingsPage` | language switch, alert toggles, alert distance, links (saved, weekly, compare, SOS, how it works, about data), logout |
| `ProfilePage` | name, email, transport mode, age band, save |
| `HowItWorksPage` | 3 steps, what it does / what it does not |
| `AboutDataPage` | source, licence, coverage, limits |

Rules: validation errors appear under the field, never as a toast; empty/loading/error states are
explicit; every string is an ARB key.

## Screen logic (BLoC)

`SettingsBloc` (locale, toggles, distance), `ProfileBloc` (load/save), static content pages.
- Locale change persists and rebuilds `MaterialApp` with `Directionality` (RTL for `ar`)

## Backend logic

| PATCH | `/auth/me` | JWT | profile + locale |
| GET | `/meta` | public | enums, app version |

Content pages are static ARB strings + a version from `/meta`; no CMS.

## Data

`users`, `driver_profiles`, `settings`.

## Acceptance criteria

1. Switching to Arabic re-renders the whole app RTL and persists across restarts.
2. Profile save validates name length and shows inline errors.
3. Logout clears tokens, cache and returns to `/login`.
4. How it works contains the exact disclaimer from `00-overview.md`.
5. About the data lists STATS19, licence, UK-only coverage and the three known limits.

## Tests

| Widget | `mobile/test/features/settings/settings_page_test.dart` | locale switch, toggles |
| BLoC | `mobile/test/features/profile/profile_bloc_test.dart` | save success/failure |

## Status

⬜ not started — issue #11, #12

Related: #11, #12
