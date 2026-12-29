import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import 'destinations.dart';

/// The pages opened from the menu along the top on a TV: a library, Genres,
/// Favorites and so on.
///
/// The router stacks each one over whatever was open, a show included. Back
/// from one goes Home all the same, since that's the page a viewer sees above
/// it in the menu. Only a page opened from inside another goes back to it.
abstract final class MenuPages {
  static final _keys = <Object>{};

  /// Whether [route] is somewhere the menu leads, rather than a title or a
  /// tool that happened to open the same way.
  @visibleForTesting
  static bool isMenuRoute(String route) {
    final path = Uri.parse(route).path;
    return path != Destinations.setup &&
        !path.startsWith('/item/') &&
        !path.startsWith(Destinations.admin);
  }

  /// Notes the page [route] was just pushed as.
  static void remember(GoRouter router, String route) {
    if (!isMenuRoute(route)) return;
    final path = Uri.parse(route).path;
    var framesLeft = 5;
    void look(Duration _) {
      final matches = router.routerDelegate.currentConfiguration.matches;
      if (matches.isNotEmpty && matches.last.matchedLocation == path) {
        _keys.add(matches.last.pageKey);
      } else if (--framesLeft > 0) {
        WidgetsBinding.instance.addPostFrameCallback(look);
      }
    }

    WidgetsBinding.instance.addPostFrameCallback(look);
    WidgetsBinding.instance.scheduleFrame();
  }

  /// Whether the page on screen came from the menu and has nothing of its own
  /// to close first.
  static bool isOnTop(GoRouter router) {
    final matches = router.routerDelegate.currentConfiguration.matches;
    if (matches.isEmpty || !_keys.contains(matches.last.pageKey)) return false;
    Route<dynamic>? top;
    router.routerDelegate.navigatorKey.currentState?.popUntil((route) {
      top = route;
      return true;
    });
    return top?.popDisposition != RoutePopDisposition.doNotPop;
  }
}
