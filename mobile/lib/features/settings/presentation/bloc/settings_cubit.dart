import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/storage/preferences.dart';

class AppSettings {
  const AppSettings({this.locale = const Locale('ar'), this.onboarded = false});

  final Locale locale;
  final bool onboarded;

  AppSettings copyWith({Locale? locale, bool? onboarded}) {
    return AppSettings(
      locale: locale ?? this.locale,
      onboarded: onboarded ?? this.onboarded,
    );
  }
}

class SettingsCubit extends Cubit<AppSettings> {
  SettingsCubit(this._preferences) : super(const AppSettings());

  final Preferences _preferences;

  void load() {
    emit(
      AppSettings(
        locale: _preferences.locale,
        onboarded: _preferences.onboardingDone,
      ),
    );
  }

  Future<void> setLocale(Locale locale) async {
    await _preferences.setLocale(locale.languageCode);
    emit(state.copyWith(locale: locale));
  }

  Future<void> toggleLocale() async {
    await setLocale(
      state.locale.languageCode == 'ar'
          ? const Locale('en')
          : const Locale('ar'),
    );
  }

  Future<void> completeOnboarding() async {
    await _preferences.setOnboarded(true);
    emit(state.copyWith(onboarded: true));
  }
}
