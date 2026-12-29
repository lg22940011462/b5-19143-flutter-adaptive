import 'package:flutter/services.dart' show rootBundle;

import '../contract.dart';
import '../data/outbox.dart' as outbox;
import '../data/repository.dart';
import '../domain/loading_rules.dart';
import '../domain/models.dart';
import '../ui/material.dart';

/// Unsent form input for one sailing. It lives above the widget tree, so no
/// layout change can dispose it.
class Draft {
  final TextEditingController plate = TextEditingController();
  final TextEditingController length = TextEditingController();
  final TextEditingController height = TextEditingController();
  final TextEditingController weight = TextEditingController();
  final ValueNotifier<int> lane = ValueNotifier<int>(1);

  void clear() {
    plate.clear();
    length.clear();
    height.clear();
    weight.clear();
  }

  void dispose() {
    plate.dispose();
    length.dispose();
    height.dispose();
    weight.dispose();
    lane.dispose();
  }
}

class HarborController extends ChangeNotifier {
  HarborController({required KeyValueStore store, required this.transport})
      : repository = HarborRepository(store);

  final HarborRepository repository;
  final HarborTransport transport;
  final Map<String, Draft> _drafts = {};

  String? _selectedId;
  String message = '';
  bool ready = false;
  bool _disposed = false;

  String? get selectedId => _selectedId;
  Snapshot get snapshot => repository.snapshot;

  Draft draftFor(String sailingId) => _drafts.putIfAbsent(sailingId, Draft.new);

  /// Synchronous when the store already has data; reads the bundled seed on
  /// first launch.
  Future<void> load() async {
    if (repository.hasData) {
      repository.migrate();
    } else {
      repository.seed(await rootBundle.loadString('assets/store_v2.json'));
    }
    ready = true;
    _notify();
    await sync();
  }

  void select(String? sailingId) {
    if (sailingId == _selectedId) return;
    _selectedId = sailingId;
    message = '';
    _notify();
  }

  void submit(String sailingId) {
    final draft = draftFor(sailingId);
    final plate = draft.plate.text.trim();
    final length = int.tryParse(draft.length.text.trim());
    final height = int.tryParse(draft.height.text.trim());
    final weight = int.tryParse(draft.weight.text.trim());
    if (plate.isEmpty ||
        length == null ||
        height == null ||
        weight == null ||
        length <= 0 ||
        height <= 0 ||
        weight <= 0) {
      message = '请填写车牌、车长、车高和车重（正整数）';
      _notify();
      return;
    }
    final lane = draft.lane.value;
    final reason = rejectionReason(snapshot.onBoard(sailingId),
        lane: lane, lengthDm: length, heightDm: height, weightKg: weight);
    if (reason != null) {
      message = reason;
      _notify();
      return;
    }
    final key = outbox.newIdempotencyKey();
    repository.enqueue(Boarding(
      id: 'Q-${key.substring(0, 12)}',
      key: key,
      sailingId: sailingId,
      plate: plate,
      lengthDm: length,
      heightDm: height,
      weightKg: weight,
      lane: lane,
      at: DateTime.now().toIso8601String(),
    ));
    draft.clear();
    message = '已登记 $plate';
    _notify();
    sync();
  }

  Future<void> sync() async {
    await outbox.drain(repository, transport);
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    for (final draft in _drafts.values) {
      draft.dispose();
    }
    super.dispose();
  }
}
