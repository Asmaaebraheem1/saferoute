# Localization

There is **no codegen**: `lib/core/localization/app_localizations.dart` is a hand-written
`LocalizationsDelegate` holding an English/Arabic string map, so the project builds on any
Flutter version without `flutter gen-l10n`.

Add a string in three places:
1. `AppStrings.en` and `AppStrings.ar` in `app_localizations.dart`
2. a typed getter at the bottom of the same class
3. a trace row in `docs/features/01-auth.md` (or the owning feature page) if it is user-facing copy
