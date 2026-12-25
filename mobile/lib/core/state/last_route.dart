import '../../features/trips/domain/trip.dart';

/// The route the user planned most recently, kept in memory so the home map can draw
/// it on demand ("Show route" button) without re-planning the trip.
class LastRouteStore {
  RouteOption? _route;

  RouteOption? get route => _route;

  void remember(RouteOption route) => _route = route;

  void clear() => _route = null;
}
