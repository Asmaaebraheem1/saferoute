import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app.dart';
import 'core/di/service_locator.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The mockups draw a 390x844 frame whose top padding includes the status bar, so the app
  // draws behind it: every page then starts at the design's 54px rhythm on every device.
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
    ),
  );
  // Bundled date symbols so `DateFormat` works in English and Arabic offline.
  await initializeDateFormatting();
  await ServiceLocator.instance.init();
  runApp(const SafeRouteApp());
}
