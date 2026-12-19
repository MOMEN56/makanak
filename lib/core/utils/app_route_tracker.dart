import 'package:flutter/widgets.dart';

class AppRouteTracker {
  AppRouteTracker._();

  static RouteSettings? currentSettings;
  static String? get currentRouteName => currentSettings?.name;
}

final appRouteObserver = AppRouteObserver();

class AppRouteObserver extends NavigatorObserver {
  @override
  void didChangeTop(Route<dynamic> topRoute, Route<dynamic>? previousTopRoute) {
    AppRouteTracker.currentSettings = topRoute.settings;
  }
}
