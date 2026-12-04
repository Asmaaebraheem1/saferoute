import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

/// Saves every screenshot taken by `integration_test/screens_test.dart` to
/// `build/screenshots/<name>.png` when run with:
///
///   flutter drive --driver=test_driver/integration_test.dart \
///     --target=integration_test/screens_test.dart -d <device>
Future<void> main() async {
  await integrationDriver(
    onScreenshot: (name, bytes, [args]) async {
      final file = File('build/screenshots/$name.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes);
      return true;
    },
  );
}
