import 'package:flutter/foundation.dart';

import '../../state/harbor_controller.dart';
import '../material.dart';
import 'adaptive_shell.dart';
import 'pane_layout.dart';

class HarborRouteParser extends RouteInformationParser<Uri> {
  const HarborRouteParser();

  @override
  Future<Uri> parseRouteInformation(RouteInformation routeInformation) =>
      SynchronousFuture<Uri>(routeInformation.uri);

  @override
  RouteInformation restoreRouteInformation(Uri configuration) =>
      RouteInformation(uri: configuration);
}

/// Maps `/sailing/:id` to the selected sailing, in both directions.
class HarborRouterDelegate extends RouterDelegate<Uri> with ChangeNotifier {
  HarborRouterDelegate(this.controller) {
    controller.addListener(notifyListeners);
  }

  final HarborController controller;
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

  @override
  Uri get currentConfiguration {
    final id = controller.selectedId;
    return Uri(path: id == null ? '/' : '/sailing/$id');
  }

  @override
  Future<void> setNewRoutePath(Uri configuration) {
    final segments = configuration.pathSegments;
    controller.select(segments.length == 2 && segments.first == 'sailing' ? segments[1] : null);
    return SynchronousFuture<void>(null);
  }

  @override
  Future<bool> popRoute() {
    final context = _navigatorKey.currentContext;
    if (context != null &&
        controller.selectedId != null &&
        paneModeOf(MediaQuery.of(context)) == PaneMode.single) {
      controller.select(null);
      return SynchronousFuture<bool>(true);
    }
    return SynchronousFuture<bool>(false);
  }

  @override
  Widget build(BuildContext context) => Navigator(
        key: _navigatorKey,
        pages: [MaterialPage<void>(child: AdaptiveShell(controller: controller))],
        onDidRemovePage: (_) {},
      );

  @override
  void dispose() {
    controller.removeListener(notifyListeners);
    super.dispose();
  }
}
