/// Public entry points.
library;

import 'package:flutter/services.dart' show rootBundle;

import 'contract.dart';
import 'data/outbox.dart';
import 'data/store.dart';
import 'ui/material.dart';
import 'ui/shell/adaptive_shell.dart';

Widget buildHarborApp({required KeyValueStore store, required HarborTransport transport}) =>
    _HarborApp(store: store, transport: transport);

/// Sends the stored pending queue without any UI.
Future<void> drainOutbox({required KeyValueStore store, required HarborTransport transport}) =>
    Outbox(HarborStore(store), transport).flush();

class _HarborApp extends StatefulWidget {
  const _HarborApp({required this.store, required this.transport});

  final KeyValueStore store;
  final HarborTransport transport;

  @override
  State<_HarborApp> createState() => _HarborAppState();
}

class _HarborAppState extends State<_HarborApp> {
  late final HarborStore _store = HarborStore(widget.store);
  late final Outbox _outbox = Outbox(_store, widget.transport);

  @override
  void initState() {
    super.initState();
    if (!_store.hasData) {
      rootBundle.loadString('assets/store_v2.json').then(_store.seed);
    }
  }

  Route<void> _home() {
    final segments =
        Uri.parse(WidgetsBinding.instance.platformDispatcher.defaultRouteName).pathSegments;
    final initial = segments.length == 2 && segments.first == 'sailing' ? segments[1] : null;
    return MaterialPageRoute<void>(
      builder: (_) => ValueListenableBuilder<int>(
        valueListenable: _store.revision,
        builder: (context, _, _) => _store.hasData
            ? AdaptiveShell(store: _store, outbox: _outbox, initialSailing: initial)
            : const SizedBox.shrink(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: '潮汐渡口检票台',
        theme: ThemeData(colorSchemeSeed: const Color(0xFF0B6E8A)),
        onGenerateInitialRoutes: (_) => [_home()],
        onGenerateRoute: (_) => _home(),
      );
}
