import '../contract.dart';
import 'board_screen.dart';
import 'material.dart';
import 'session.dart';

class FerryRoot extends StatefulWidget {
  const FerryRoot({required this.store, required this.transport, super.key});

  final KeyValueStore store;
  final HarborTransport transport;

  @override
  State<FerryRoot> createState() => _FerryRootState();
}

class _FerryRootState extends State<FerryRoot> with WidgetsBindingObserver {
  late final FerrySession _session = FerrySession(widget.store, widget.transport);

  @override
  void initState() {
    super.initState();
    // Registered before MaterialApp's own observer, so URL changes land here.
    WidgetsBinding.instance.addObserver(this);
    _session.selected.value = _sailingIn(
      Uri.parse(WidgetsBinding.instance.platformDispatcher.defaultRouteName),
    );
    _session.start();
  }

  static String? _sailingIn(Uri uri) {
    final segments = uri.pathSegments;
    return segments.length == 2 && segments.first == 'sailing' ? segments[1] : null;
  }

  @override
  Future<bool> didPushRouteInformation(RouteInformation routeInformation) async {
    _session.openRoute(routeInformation.uri);
    return true;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _session.dispose();
    super.dispose();
  }

  Route<void> _home() => MaterialPageRoute<void>(builder: (_) => BoardScreen(session: _session));

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: '潮汐渡口检票台',
        theme: ThemeData(colorSchemeSeed: const Color(0xFF0B6E8A)),
        onGenerateInitialRoutes: (_) => [_home()],
        onGenerateRoute: (_) => _home(),
      );
}
