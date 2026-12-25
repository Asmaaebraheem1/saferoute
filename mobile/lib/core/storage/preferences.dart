import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Small key/value store for tokens and user choices.
class Preferences {
  Preferences(this._prefs);

  final SharedPreferences _prefs;

  static const _kAccess = 'auth.access_token';
  static const _kRefresh = 'auth.refresh_token';
  static const _kUserId = 'auth.user_id';
  static const _kEmail = 'auth.email';
  static const _kName = 'auth.display_name';
  static const _kRole = 'auth.role';
  static const _kMode = 'profile.transport_mode';
  static const _kAge = 'profile.age_band';
  static const _kLocale = 'settings.locale';
  static const _kOnboarded = 'settings.onboarded';
  static const _kFilterMode = 'map.filter_mode';
  static const _kFilterWhen = 'map.filter_when';
  static const _kFilterSerious = 'map.filter_serious';
  static const _kHomeAreaId = 'profile.home_area_id';
  static const _kSosContacts = 'sos.contacts';

  static Future<Preferences> create() async {
    return Preferences(await SharedPreferences.getInstance());
  }

  String? get accessToken => _prefs.getString(_kAccess);
  String? get refreshToken => _prefs.getString(_kRefresh);
  int? get userId => _prefs.getInt(_kUserId);
  String? get email => _prefs.getString(_kEmail);
  String? get displayName => _prefs.getString(_kName);
  String get role => _prefs.getString(_kRole) ?? 'guest';
  String get transportMode => _prefs.getString(_kMode) ?? 'car';
  String get ageBand => _prefs.getString(_kAge) ?? '25-34';
  int? get homeAreaId => _prefs.getInt(_kHomeAreaId);
  bool get onboardingDone => _prefs.getBool(_kOnboarded) ?? false;

  /// User-editable SOS contacts, stored as a JSON string per entry.
  List<String> get sosContacts =>
      _prefs.getStringList(_kSosContacts) ?? const [];

  Future<void> saveSosContacts(List<String> contacts) =>
      _prefs.setStringList(_kSosContacts, contacts);

  /// Map filter choices, persisted so "Apply" survives a restart and is read by the map.
  String get filterMode => _prefs.getString(_kFilterMode) ?? transportMode;
  String get filterWhen => _prefs.getString(_kFilterWhen) ?? 'any';
  bool get filterSerious => _prefs.getBool(_kFilterSerious) ?? false;

  bool get isLoggedIn => accessToken != null && refreshToken != null;

  Locale get locale {
    final code = _prefs.getString(_kLocale) ?? 'ar';
    return Locale(code == 'ar' ? 'ar' : 'en');
  }

  Future<void> setLocale(String code) async {
    await _prefs.setString(_kLocale, code == 'ar' ? 'ar' : 'en');
  }

  Future<void> setOnboarded(bool value) async {
    await _prefs.setBool(_kOnboarded, value);
  }

  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    await _prefs.setString(_kAccess, accessToken);
    await _prefs.setString(_kRefresh, refreshToken);
  }

  Future<void> saveUser({
    required int id,
    required String email,
    required String displayName,
    required String role,
    String? transportMode,
    String? ageBand,
    int? homeAreaId,
  }) async {
    await _prefs.setInt(_kUserId, id);
    await _prefs.setString(_kEmail, email);
    await _prefs.setString(_kName, displayName);
    await _prefs.setString(_kRole, role);
    if (transportMode != null) await _prefs.setString(_kMode, transportMode);
    if (ageBand != null) await _prefs.setString(_kAge, ageBand);
    if (homeAreaId != null) {
      await _prefs.setInt(_kHomeAreaId, homeAreaId);
    }
  }

  Future<void> saveProfile({
    required String transportMode,
    required String ageBand,
  }) async {
    await _prefs.setString(_kMode, transportMode);
    await _prefs.setString(_kAge, ageBand);
  }

  Future<void> saveFilter({
    required String mode,
    required String when,
    required bool serious,
  }) async {
    await _prefs.setString(_kFilterMode, mode);
    await _prefs.setString(_kFilterWhen, when);
    await _prefs.setBool(_kFilterSerious, serious);
  }

  Future<void> clearFilter() async {
    await _prefs.remove(_kFilterMode);
    await _prefs.remove(_kFilterWhen);
    await _prefs.remove(_kFilterSerious);
  }

  Future<void> clearTokens() async {
    await _prefs.remove(_kAccess);
    await _prefs.remove(_kRefresh);
    await _prefs.remove(_kUserId);
    await _prefs.remove(_kRole);
    await _prefs.remove(_kHomeAreaId);
  }
}
