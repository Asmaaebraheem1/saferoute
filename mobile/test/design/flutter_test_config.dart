import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Loads the app's real fonts (Inter + IBM Plex Sans Arabic) into the test engine so the
/// design screenshots render the same glyphs as the mockup previews instead of the
/// default test font. Only affects `test/design/**`.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final file in files) {
      final bytes = File('assets/fonts/$file').readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }

  await load('Inter', [
    'Inter-400.ttf',
    'Inter-500.ttf',
    'Inter-600.ttf',
    'Inter-700.ttf',
    'Inter-800.ttf',
  ]);
  await load('IBMPlexSansArabic', [
    'IBMPlexSansArabic-400.ttf',
    'IBMPlexSansArabic-500.ttf',
    'IBMPlexSansArabic-600.ttf',
    'IBMPlexSansArabic-700.ttf',
  ]);

  return testMain();
}
