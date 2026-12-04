# feat(mobile): scaffold the Flutter app shell, router, theme, l10n and Dio

## Context / why

No mobile project exists. All 26 screens need a router, a theme, EN/AR localization, a single Dio
client with refresh-once, and a local SQLite cache helper.

## Goal

`flutter run` boots to Splash and can navigate to a placeholder for all 26 routes, in EN and AR.

## Scope

- In: pubspec, hand-written `AppLocalizations` (EN+AR, no codegen), theme, go_router with 26 routes, ApiClient, AppDatabase v1, AuthBloc, error mapping, shared widget kit
- Out: the real screens, API calls beyond `/meta`

## Acceptance criteria

1. App boots, Splash → Onboarding → Login placeholder in `en` and `ar`.
2. Locale switch rebuilds the app with RTL.
3. All 26 route paths exist and resolve without an exception.
4. `flutter analyze` zero issues; `flutter test --coverage` ≥ 50%.
5. `dart format --set-exit-if-changed` clean.

## Tasks

- [ ] `pubspec.yaml` (bloc, dio, go_router, freezed, json_serializable, sqflite, secure_storage, intl, flutter_localizations)
- [ ] `app_localizations.dart` with both languages complete (test asserts identical key sets)
- [ ] `app/theme`, `app/router`, `app/l10n`, `app/session`
- [ ] `core/network/api_client.dart` (refresh-once, error mapping)
- [ ] `core/database/app_database.dart` (v1 tables)
- [ ] `core/widgets/` (band chip, empty state, loading, error retry)
- [ ] tests: router smoke, api client mapping, session bloc

## Affected areas

mobile, chore

## Test plan

- Unit: ApiClient error mapping, SessionBloc guest/auth
- Widget: splash renders, router resolves 26 paths
- Manual: `flutter run` on the emulator

## Documentation to update

- `docs/03-project-structure.md`, `docs/mobile/README.md`, `docs/status.md`

## References

- Feature pages: all under `docs/features/`. Part of #1
- Branch: `dev/3-<slug>`
