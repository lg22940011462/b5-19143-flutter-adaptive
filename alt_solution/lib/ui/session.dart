import 'package:flutter/services.dart' show SystemNavigator, rootBundle;

import '../contract.dart';
import '../data/outbox.dart' as outbox;
import '../data/repository.dart';
import '../domain/models.dart';
import 'material.dart';

/// Data access shared by the screens: two notifiers and the repository.
class FerrySession {
  FerrySession(KeyValueStore store, this.transport) : repository = HarborRepository(store);

  final HarborRepository repository;
  final HarborTransport transport;

  /// Sailing shown in the detail area, mirrored to the `/sailing/:id` route.
  final ValueNotifier<String?> selected = ValueNotifier<String?>(null);

  /// Bumped whenever stored data changes.
  final ValueNotifier<int> revision = ValueNotifier<int>(0);
  bool _disposed = false;

  Future<void> start() async {
    if (repository.hasData) {
      repository.migrate();
    } else {
      repository.seed(await rootBundle.loadString('assets/store_v2.json'));
    }
    _changed();
    await sync();
  }

  void open(String? sailingId) {
    if (selected.value == sailingId) return;
    selected.value = sailingId;
    SystemNavigator.routeInformationUpdated(
      uri: Uri(path: sailingId == null ? '/' : '/sailing/$sailingId'),
    );
  }

  void openRoute(Uri uri) {
    final segments = uri.pathSegments;
    open(segments.length == 2 && segments.first == 'sailing' ? segments[1] : null);
  }

  void checkIn(Boarding boarding) {
    repository.enqueue(boarding);
    _changed();
    sync();
  }

  Future<void> sync() async {
    await outbox.drain(repository, transport);
    _changed();
  }

  void _changed() {
    if (!_disposed) revision.value++;
  }

  void dispose() {
    _disposed = true;
    selected.dispose();
    revision.dispose();
  }
}
