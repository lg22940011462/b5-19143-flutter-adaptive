/// Public entry points. Alternative solution: form state stays in widget
/// [State], which survives layout changes because its subtree moves with a
/// [GlobalKey]. Hinges are avoided with [DisplayFeatureSubScreen].
library;

import 'contract.dart';
import 'data/outbox.dart' as outbox;
import 'data/repository.dart';
import 'ui/material.dart';
import 'ui/root.dart';

Widget buildHarborApp({required KeyValueStore store, required HarborTransport transport}) =>
    FerryRoot(store: store, transport: transport);

/// Sends the stored pending queue without any UI.
Future<void> drainOutbox({required KeyValueStore store, required HarborTransport transport}) =>
    outbox.drain(HarborRepository(store), transport);
