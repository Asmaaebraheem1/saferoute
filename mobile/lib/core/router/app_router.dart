import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/alerts/presentation/alerts_page.dart';
import '../../features/auth/presentation/forgot_password_page.dart';
import '../../features/auth/presentation/login_page.dart';
import '../../features/auth/presentation/profile_page.dart';
import '../../features/auth/presentation/setup_page.dart';
import '../../features/auth/presentation/signup_page.dart';
import '../../features/emergency/presentation/sos_page.dart';
import '../../features/map/presentation/home_page.dart';
import '../../features/map/presentation/map_filter_page.dart';
import '../../features/map/presentation/place_details_page.dart';
import '../../features/map/presentation/search_page.dart';
import '../../features/onboarding/presentation/onboarding_page.dart';
import '../../features/predict/presentation/best_time_page.dart';
import '../../features/predict/presentation/check_trip_page.dart';
import '../../features/predict/presentation/result_page.dart';
import '../../features/reports/presentation/compare_page.dart';
import '../../features/reports/presentation/weekly_report_page.dart';
import '../../features/route/presentation/drive_page.dart';
import '../../features/route/presentation/route_page.dart';
import '../../features/route/presentation/trip_summary_page.dart';
import '../../features/saved/presentation/saved_page.dart';
import '../../features/settings/presentation/how_it_works_page.dart';
import '../../features/settings/presentation/permissions_page.dart';
import '../../features/settings/presentation/settings_page.dart';
import '../../features/splash/presentation/splash_page.dart';
import '../../features/trips/domain/trip.dart';
import '../../features/trips/presentation/share_trip_page.dart';

/// All 26 screens, one route each. Extra objects are typed maps (documented in
/// docs/mobile/README.md) so a deep link never crashes on a missing argument.
class AppRouter {
  AppRouter._();

  static GoRouter create() {
    return GoRouter(
      initialLocation: '/splash',
      routes: [
        GoRoute(
          path: '/splash',
          builder: (context, state) => const SplashPage(),
        ),
        GoRoute(
          path: '/onboarding',
          builder: (context, state) => const OnboardingPage(),
        ),
        GoRoute(path: '/login', builder: (context, state) => const LoginPage()),
        GoRoute(
          path: '/signup',
          builder: (context, state) => const SignupPage(),
        ),
        GoRoute(
          path: '/forgot',
          builder: (context, state) => const ForgotPasswordPage(),
        ),
        GoRoute(path: '/setup', builder: (context, state) => const SetupPage()),
        GoRoute(path: '/home', builder: (context, state) => const HomePage()),
        GoRoute(
          path: '/search',
          builder: (context, state) => const SearchPage(),
        ),
        GoRoute(
          path: '/filter',
          builder: (context, state) => const MapFilterPage(),
        ),
        GoRoute(
          path: '/place/:id',
          builder: (context, state) => PlaceDetailsPage(
            identifier: Uri.decodeComponent(state.pathParameters['id'] ?? ''),
          ),
        ),
        GoRoute(
          path: '/check',
          builder: (context, state) {
            final extra =
                (state.extra as Map?)?.cast<String, dynamic>() ?? const {};
            return CheckTripPage(
              initialCellId: extra['cellId'] as String?,
              initialAreaId: (extra['areaId'] as num?)?.toInt(),
              initialLat: (extra['lat'] as num?)?.toDouble(),
              initialLng: (extra['lng'] as num?)?.toDouble(),
            );
          },
        ),
        GoRoute(
          path: '/result',
          builder: (context, state) {
            final extra =
                (state.extra as Map?)?.cast<String, dynamic>() ?? const {};
            final plan = extra['plan'] as TripPlan?;
            if (plan == null) return const CheckTripPage();
            return ResultPage(
              plan: plan,
              hour: (extra['hour'] as num?)?.toInt() ?? DateTime.now().hour,
              dayOfWeek: (extra['dayOfWeek'] as num?)?.toInt() ??
                  DateTime.now().weekday,
              month: (extra['month'] as num?)?.toInt() ?? DateTime.now().month,
              mode: extra['mode'] as String? ?? 'car',
              destLat: (extra['destLat'] as num?)?.toDouble(),
              destLng: (extra['destLng'] as num?)?.toDouble(),
              destName: extra['destName'] as String?,
              originName: extra['originName'] as String?,
              destAreaId: (extra['destAreaId'] as num?)?.toInt(),
            );
          },
        ),
        GoRoute(
          path: '/route',
          builder: (context, state) {
            final extra =
                (state.extra as Map?)?.cast<String, dynamic>() ?? const {};
            final plan = extra['plan'] as TripPlan?;
            final selected = extra['selected'] as RouteOption?;
            if (plan == null || selected == null) return const CheckTripPage();
            return RoutePage(
              plan: plan,
              selected: selected,
              destName: extra['destName'] as String?,
              originName: extra['originName'] as String?,
            );
          },
        ),
        GoRoute(
          path: '/drive',
          builder: (context, state) {
            final extra =
                (state.extra as Map?)?.cast<String, dynamic>() ?? const {};
            final plan = extra['plan'] as TripPlan?;
            final selected = extra['selected'] as RouteOption?;
            if (plan == null || selected == null) return const CheckTripPage();
            return DrivePage(plan: plan, selected: selected);
          },
        ),
        GoRoute(
          path: '/summary',
          builder: (context, state) {
            final extra =
                (state.extra as Map?)?.cast<String, dynamic>() ?? const {};
            return TripSummaryPage(
              tripId: (extra['tripId'] as num?)?.toInt(),
              plan: extra['plan'] as TripPlan?,
              selected: extra['selected'] as RouteOption?,
            );
          },
        ),
        GoRoute(
          path: '/best-time',
          builder: (context, state) {
            final extra =
                (state.extra as Map?)?.cast<String, dynamic>() ?? const {};
            return BestTimePage(
              lat: (extra['lat'] as num?)?.toDouble(),
              lng: (extra['lng'] as num?)?.toDouble(),
            );
          },
        ),
        GoRoute(path: '/saved', builder: (context, state) => const SavedPage()),
        GoRoute(
          path: '/alerts',
          builder: (context, state) => const AlertsPage(),
        ),
        GoRoute(
          path: '/weekly',
          builder: (context, state) => const WeeklyReportPage(),
        ),
        GoRoute(
          path: '/compare',
          builder: (context, state) => const ComparePage(),
        ),
        GoRoute(path: '/sos', builder: (context, state) => const SosPage()),
        GoRoute(
          path: '/share',
          builder: (context, state) {
            final extra =
                (state.extra as Map?)?.cast<String, dynamic>() ?? const {};
            return ShareTripPage(
              tripId: (extra['tripId'] as num?)?.toInt(),
              route: extra['route'] as RouteOption?,
            );
          },
        ),
        GoRoute(
          path: '/profile',
          builder: (context, state) => const ProfilePage(),
        ),
        GoRoute(
          path: '/settings',
          builder: (context, state) => const SettingsPage(),
        ),
        GoRoute(
          path: '/permissions',
          builder: (context, state) => const PermissionsPage(),
        ),
        GoRoute(
          path: '/how-it-works',
          builder: (context, state) => const HowItWorksPage(),
        ),
      ],
      errorBuilder: (context, state) => Scaffold(
        appBar: AppBar(title: const Text('SafeRoute')),
        body: Center(child: Text(state.error?.toString() ?? 'Not found')),
      ),
    );
  }
}
