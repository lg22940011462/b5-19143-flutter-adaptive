/// Public entry points. Reference solution: state lifted into one
/// [ChangeNotifier] above the router, with a hand-written pane layout.
library;

import 'contract.dart';
import 'data/outbox.dart' as outbox;
import 'data/repository.dart';
import 'state/harbor_controller.dart';
import 'ui/material.dart';
import 'ui/shell/router.dart';

Widget buildHarborApp({required KeyValueStore store, required HarborTransport transport}) =>
    _HarborApp(store: store, transport: transport);

/// Sends the stored pending queue without any UI.
Future<void> drainOutbox({required KeyValueStore store, required HarborTransport transport}) =>
    outbox.drain(HarborRepository(store), transport);

class _HarborApp extends StatefulWidget {
  const _HarborApp({required this.store, required this.transport});

  final KeyValueStore store;
  final HarborTransport transport;

  @override
  State<_HarborApp> createState() => _HarborAppState();
}

class _HarborAppState extends State<_HarborApp> {
  late final HarborController _controller =
      HarborController(store: widget.store, transport: widget.transport);
  late final HarborRouterDelegate _delegate = HarborRouterDelegate(_controller);
  final RootBackButtonDispatcher _back = RootBackButtonDispatcher();

  @override
  void initState() {
    super.initState();
    _controller.load();
  }

  @override
  void dispose() {
    _delegate.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
        title: '潮汐渡口检票台',
        theme: ThemeData(colorSchemeSeed: const Color(0xFF0B6E8A)),
        routerDelegate: _delegate,
        routeInformationParser: const HarborRouteParser(),
        backButtonDispatcher: _back,
      );
}
