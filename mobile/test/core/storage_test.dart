import 'package:flutter_test/flutter_test.dart';
import 'package:saferoute/core/storage/preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('defaults are safe for a guest', () async {
    final prefs = await Preferences.create();
    expect(prefs.isLoggedIn, isFalse);
    expect(prefs.role, 'guest');
    expect(prefs.transportMode, 'car');
    expect(prefs.locale.languageCode, 'ar');
  });

  test('tokens and user survive a reload', () async {
    final prefs = await Preferences.create();
    await prefs.saveTokens(accessToken: 'a', refreshToken: 'r');
    await prefs.saveUser(
      id: 7,
      email: 'driver@saferoute.app',
      displayName: 'Sara',
      role: 'driver',
      transportMode: 'bicycle',
    );
    final reloaded = await Preferences.create();
    expect(reloaded.isLoggedIn, isTrue);
    expect(reloaded.userId, 7);
    expect(reloaded.displayName, 'Sara');
    expect(reloaded.transportMode, 'bicycle');
    expect(reloaded.locale.languageCode, 'ar');
  });

  test('locale and onboarding flags persist', () async {
    final prefs = await Preferences.create();
    await prefs.setLocale('en');
    await prefs.setOnboarded(true);
    final reloaded = await Preferences.create();
    expect(reloaded.locale.languageCode, 'en');
    expect(reloaded.onboardingDone, isTrue);
  });

  test('clearing tokens keeps the profile', () async {
    final prefs = await Preferences.create();
    await prefs.saveTokens(accessToken: 'a', refreshToken: 'r');
    await prefs.saveUser(
      id: 1,
      email: 'e@x.com',
      displayName: 'N',
      role: 'driver',
    );
    await prefs.clearTokens();
    expect(prefs.isLoggedIn, isFalse);
    expect(prefs.displayName, 'N');
  });
}
