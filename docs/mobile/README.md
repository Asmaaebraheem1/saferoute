# Mobile — Flutter app

## Structure

```
mobile/lib/
├── main.dart              composition root (DI, runApp)
├── app/                   app widget, router, theme, l10n, shell, session
├── core/                  config, network (Dio), database (sqflite), error, format,
│                          widgets, location, notifications
└── features/<feature>/
    ├── data/              dto, remote/local datasource, repository impl
    ├── domain/            entities, repository contract, use cases
    └── presentation/      bloc, pages, widgets
```

## Conventions

- BLoC only (`flutter_bloc`); one BLoC per feature concern.
- `freezed` + `json_serializable` for entities/DTOs; no hand-written `copyWith`.
- One `ApiClient` (Dio): base URL, auth, refresh-once, error mapping, debug logging only.
- One `AppDatabase` (sqflite): versioned migrations; cache only, never the source of truth.
- Tokens in `flutter_secure_storage`; refresh-once interceptor; logout clears storage + cache.
- Every user-facing string is an ARB key; EN + AR; RTL verified per screen.
- No business logic in widgets; no Dio/sqflite calls outside `data/`.

## Routes (26 screens, from the design)

| Path | Screen | Auth | Source screen |
|---|---|---|---|
| `/splash` | Splash | public | 01 |
| `/onboarding` | Welcome tour | public | 18 |
| `/login` | Log in | public | 02 |
| `/signup` | Sign up | public | 03 |
| `/forgot-password` | Forgot password | public | 04 |
| `/home` | Home · map | public | 05 |
| `/search` | Search place | public | 06 |
| `/check` | Check my trip | public | 07 |
| `/result` | Result | public | 08 |
| `/place/:cellId` | Place details | public | 09 |
| `/settings` | Settings | public | 10 |
| `/permissions` | Permissions | public | 11 |
| `/about-you` | About you | public | 12 |
| `/route` | Safest route | public | 13 |
| `/drive` | Drive mode | JWT | 14 |
| `/trip-summary` | Trip summary | JWT | 15 |
| `/saved` | Saved | JWT | 16 |
| `/alerts` | Alerts | JWT | 17 |
| `/filter` | Map filter | public | 19 |
| `/best-time` | Best time to leave | public | 20 |
| `/compare` | Compare areas | public | 21 |
| `/weekly` | Weekly report | JWT | 22 |
| `/emergency` | Emergency | JWT | 23 |
| `/share-trip` | Share trip | JWT | 24 |
| `/profile` | My profile | JWT | 25 |
| `/how-it-works` | How it works | public | 26 |

Guards: driver-only routes redirect to `/login` when the session is anonymous; `/splash` and
`/onboarding` are shown once (`settings` table flag).

## Localization (no codegen)

`lib/core/localization/app_localizations.dart` is a hand-written delegate with two complete string
maps (`AppStrings.en`, `AppStrings.ar`). There is no `flutter gen-l10n` step, no `l10n.yaml` and no
`.arb` files, so the project builds on any Flutter version and `flutter analyze` never depends on a
generated file.

Adding a string: add the key to both maps, then read it with `l.t('namespace.key')`
(`l.t('map.risk.cells', {'count': '12'})` for interpolation). `test/core/localization_test.dart`
fails if the two maps drift apart.

## Local database (cache only)

| Table | Version | Purpose |
|---|---|---|
| `cache_meta` | v1 | last successful sync stamps (`hotspots_synced_at`) shown in the offline banner |
| `cache_areas` | v1 | area list for search |
| `cache_hotspots` | v1 | cells by year (GeoJSON properties) |
| `pending_actions` | v1 | saved-place / alert actions queued offline |
| `settings` | v1 | locale, onboarding seen, filters, last city |

## Commands

```cmd
cd mobile
flutter create --platforms=android,ios --project-name saferoute .
flutter pub get
flutter analyze
flutter test --coverage
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:5000/api/v1
```

## Base URL

`API_BASE_URL` from `--dart-define`; default `http://10.0.2.2:5000/api/v1` for the Android emulator.
A physical phone needs `HOST=0.0.0.0` on the backend and the PC LAN IP here.

## Guest vs driver

- Guest: `/home`, `/search`, `/check`, `/result`, `/place`, `/filter`, `/best-time`, `/compare`,
  `/how-it-works`, part of `/settings`.
- Driver: `/drive`, `/trip-summary`, `/saved`, `/alerts`, `/weekly`, `/emergency`, `/share-trip`,
  `/profile` + all guest screens.
- The shell hides driver actions instead of showing disabled buttons, and offers "Continue as guest".

Related: #3
