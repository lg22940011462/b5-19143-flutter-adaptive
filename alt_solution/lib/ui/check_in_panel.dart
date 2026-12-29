import '../data/outbox.dart' show newIdempotencyKey;
import '../domain/loading_rules.dart';
import '../domain/models.dart';
import 'material.dart';
import 'session.dart';

class _Draft {
  final TextEditingController plate = TextEditingController();
  final TextEditingController length = TextEditingController();
  final TextEditingController height = TextEditingController();
  final TextEditingController weight = TextEditingController();
  int lane = 1;
  String message = '';

  void dispose() {
    plate.dispose();
    length.dispose();
    height.dispose();
    weight.dispose();
  }
}

/// Check-in form, queue and lane occupancy for one sailing. Drafts are held in
/// this State, which the parent keeps alive with a GlobalKey.
class CheckInPanel extends StatefulWidget {
  const CheckInPanel({
    required this.session,
    required this.sailingId,
    required this.showBack,
    required this.laneWidth,
    required this.inlineLanes,
    super.key,
  });

  final FerrySession session;
  final String sailingId;
  final bool showBack;

  /// Width of the separate lane column, or null when there is none.
  final double? laneWidth;
  final bool inlineLanes;

  @override
  State<CheckInPanel> createState() => _CheckInPanelState();
}

class _CheckInPanelState extends State<CheckInPanel> {
  final Map<String, _Draft> _drafts = {};

  _Draft get _draft => _drafts.putIfAbsent(widget.sailingId, _Draft.new);

  List<Boarding> get _onBoard => widget.session.repository.snapshot.onBoard(widget.sailingId);

  @override
  void dispose() {
    for (final draft in _drafts.values) {
      draft.dispose();
    }
    super.dispose();
  }

  void _submit() {
    final draft = _draft;
    final plate = draft.plate.text.trim();
    final numbers = [draft.length, draft.height, draft.weight]
        .map((c) => int.tryParse(c.text.trim()))
        .toList();
    if (plate.isEmpty || numbers.any((n) => n == null || n <= 0)) {
      setState(() => draft.message = '请填写车牌、车长、车高和车重（正整数）');
      return;
    }
    final [length!, height!, weight!] = numbers;
    final reason = rejectionReason(_onBoard,
        lane: draft.lane, lengthDm: length, heightDm: height, weightKg: weight);
    if (reason != null) {
      setState(() => draft.message = reason);
      return;
    }
    final key = newIdempotencyKey();
    setState(() {
      draft.message = '已登记 $plate';
      for (final c in [draft.plate, draft.length, draft.height, draft.weight]) {
        c.clear();
      }
    });
    widget.session.checkIn(Boarding(
      id: 'A-${key.substring(0, 12)}',
      key: key,
      sailingId: widget.sailingId,
      plate: plate,
      lengthDm: length,
      heightDm: height,
      weightKg: weight,
      lane: draft.lane,
      at: DateTime.now().toIso8601String(),
    ));
  }

  Widget _field(String key, String label, TextEditingController controller, TextInputType type) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: TextField(
          key: ValueKey(key),
          controller: controller,
          keyboardType: type,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
          decoration: InputDecoration(labelText: label),
        ),
      );

  Widget _lanes() {
    final draft = _draft;
    return ListenableBuilder(
      listenable: draft.length,
      builder: (context, _) {
        final onBoard = _onBoard;
        final typed = int.tryParse(draft.length.text.trim()) ?? 0;
        final sides = sideWeights(onBoard);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var lane = 1; lane <= laneCount; lane++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('车道 $lane · 限高 ${heightLimitDm(lane)} 分米'),
                    Text('${usedDm(onBoard, lane)}/$laneLengthDm',
                        key: ValueKey('lane-used-$lane')),
                    if (lane == draft.lane && typed > 0)
                      Text('${usedAfter(onBoard, lane, typed)}/$laneLengthDm（装入后）',
                          key: ValueKey('lane-preview-$lane')),
                  ],
                ),
              ),
            Text('左舷 ${sides.port} kg，右舷 ${sides.starboard} kg',
                key: const ValueKey('side-weights')),
          ],
        );
      },
    );
  }

  Widget _form(BuildContext context, List<Boarding> records) {
    final draft = _draft;
    const touch = Size(56, 48);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (widget.showBack)
              TextButton(
                key: const ValueKey('back-to-list'),
                style: TextButton.styleFrom(minimumSize: touch),
                onPressed: () => widget.session.open(null),
                child: const Text('‹ 班次'),
              ),
            Text('${widget.sailingId} 检票',
                key: const ValueKey('detail-title'),
                style: Theme.of(context).textTheme.titleMedium),
          ],
        ),
        _field('plate-field', '车牌', draft.plate, TextInputType.text),
        _field('length-field', '车长（分米）', draft.length, TextInputType.number),
        _field('height-field', '车高（分米）', draft.height, TextInputType.number),
        _field('weight-field', '车重（kg）', draft.weight, TextInputType.number),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (var lane = 1; lane <= laneCount; lane++)
              ElevatedButton(
                key: ValueKey('lane-$lane'),
                style: ElevatedButton.styleFrom(
                  minimumSize: touch,
                  tapTargetSize: MaterialTapTargetSize.padded,
                ),
                onPressed: () => setState(() => draft.lane = lane),
                child: Text(lane == draft.lane ? '● $lane' : '$lane'),
              ),
            Text('车道 ${draft.lane}', key: const ValueKey('selected-lane')),
          ],
        ),
        const SizedBox(height: 8),
        FilledButton(
          key: const ValueKey('confirm-boarding'),
          style: FilledButton.styleFrom(
            minimumSize: touch,
            tapTargetSize: MaterialTapTargetSize.padded,
          ),
          onPressed: _submit,
          child: const Text('确认登船'),
        ),
        Text(draft.message, key: const ValueKey('boarding-message')),
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            TextButton(
              key: const ValueKey('sync-now'),
              style: TextButton.styleFrom(
                minimumSize: touch,
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
              onPressed: widget.session.sync,
              child: const Text('补传队列'),
            ),
            Text('待传 ${widget.session.repository.snapshot.outbox.length}',
                key: const ValueKey('pending-count')),
            Text('共 ${records.length} 条', key: const ValueKey('record-count')),
          ],
        ),
        if (widget.inlineLanes) _lanes(),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final records = _onBoard;
    final laneWidth = widget.laneWidth;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Material(
            key: const ValueKey('pane-detail'),
            child: FocusTraversalGroup(
              child: SafeArea(
                child: CustomScrollView(
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.all(8),
                      sliver: SliverToBoxAdapter(child: _form(context, records)),
                    ),
                    SliverList.separated(
                      itemCount: records.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final record = records[index];
                        return Container(
                          key: ValueKey('record-${record.id}'),
                          padding: const EdgeInsets.all(8),
                          child: Text(
                            '${record.plate}\n车道 ${record.lane}，${record.lengthDm} 分米，'
                            '${record.pending ? '待传' : '已传'}',
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (laneWidth != null)
          SizedBox(
            width: laneWidth,
            child: Material(
              key: const ValueKey('pane-lanes'),
              child: SafeArea(
                child: SingleChildScrollView(padding: const EdgeInsets.all(12), child: _lanes()),
              ),
            ),
          ),
      ],
    );
  }
}
