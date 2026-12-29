import '../data/outbox.dart';
import '../data/store.dart';
import '../domain/loading.dart';
import '../domain/vehicle.dart';
import 'material.dart';

class DetailPage extends StatefulWidget {
  const DetailPage({
    required this.store,
    required this.outbox,
    required this.sailingId,
    super.key,
  });

  final HarborStore store;
  final Outbox outbox;
  final String sailingId;

  @override
  State<DetailPage> createState() => _DetailPageState();
}

class _DetailPageState extends State<DetailPage> {
  final TextEditingController _plate = TextEditingController();
  final TextEditingController _length = TextEditingController();
  final TextEditingController _height = TextEditingController();
  final TextEditingController _weight = TextEditingController();
  int _lane = 1;
  String _message = '';

  @override
  void initState() {
    super.initState();
    widget.outbox.flush();
  }

  @override
  void dispose() {
    _plate.dispose();
    _length.dispose();
    _height.dispose();
    _weight.dispose();
    super.dispose();
  }

  void _submit() {
    final plate = _plate.text.trim();
    final lengthDm = int.tryParse(_length.text.trim()) ?? 0;
    final height = int.tryParse(_height.text.trim()) ?? 0;
    final weight = int.tryParse(_weight.text.trim()) ?? 0;
    if (plate.isEmpty || lengthDm <= 0 || height <= 0 || weight <= 0) {
      setState(() => _message = '请填写车牌、车长、车高和车重（正整数）');
      return;
    }
    final vehicle = Vehicle(
      id: 'Q-${DateTime.now().microsecondsSinceEpoch}',
      sailingId: widget.sailingId,
      plate: plate,
      lengthM: lengthDm / 10,
      heightDm: height,
      weightKg: weight,
      lane: _lane,
      at: DateTime.now().toIso8601String(),
    );
    final reason = rejectionReason(widget.store.onBoard(widget.sailingId), vehicle);
    if (reason != null) {
      setState(() => _message = reason);
      return;
    }
    setState(() => _message = '已登记 $plate');
    for (final c in [_plate, _length, _height, _weight]) {
      c.clear();
    }
    widget.store.enqueue(vehicle);
    widget.outbox.flush();
  }

  Widget _field(String key, String label, TextEditingController controller, {bool number = true}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: TextField(
          key: ValueKey(key),
          controller: controller,
          keyboardType: number ? TextInputType.number : TextInputType.text,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
          decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        resizeToAvoidBottomInset: false,
        appBar: AppBar(
          title: Text('班次 ${widget.sailingId}', key: const ValueKey('detail-title')),
        ),
        body: ValueListenableBuilder<int>(
          valueListenable: widget.store.revision,
          builder: (context, _, _) {
            final records = widget.store.onBoard(widget.sailingId);
            final pending = {for (final v in widget.store.pending()) v.id};
            return CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.all(8),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _field('plate-field', '车牌', _plate, number: false),
                        _field('length-field', '车长（分米）', _length),
                        _field('height-field', '车高（分米）', _height),
                        _field('weight-field', '车重（kg）', _weight),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (var lane = 1; lane <= laneCount; lane++)
                              OutlinedButton(
                                key: ValueKey('lane-$lane'),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(64, 48),
                                  tapTargetSize: MaterialTapTargetSize.padded,
                                ),
                                onPressed: () => setState(() => _lane = lane),
                                child: Text('$lane 道'),
                              ),
                          ],
                        ),
                        Text('已选 $_lane 道', key: const ValueKey('selected-lane')),
                        Text(_message, key: const ValueKey('boarding-message')),
                        for (var lane = 1; lane <= laneCount; lane++)
                          Row(
                            children: [
                              Text('$lane 道 '),
                              Text(
                                '${usedDm(records, lane)}/$laneLengthDm',
                                key: ValueKey('lane-used-$lane'),
                              ),
                            ],
                          ),
                        Wrap(
                          spacing: 12,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text('待传 ${pending.length}', key: const ValueKey('pending-count')),
                            OutlinedButton(
                              key: const ValueKey('sync-now'),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(96, 48),
                                tapTargetSize: MaterialTapTargetSize.padded,
                              ),
                              onPressed: widget.outbox.flush,
                              child: const Text('立即补传'),
                            ),
                            Text('记录 ${records.length} 条', key: const ValueKey('record-count')),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                SliverFixedExtentList(
                  itemExtent: 56,
                  delegate: SliverChildBuilderDelegate(
                    childCount: records.length,
                    (context, index) {
                      final v = records[index];
                      return Padding(
                        key: ValueKey('record-${v.id}'),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(v.plate, style: const TextStyle(fontSize: 16)),
                            Text(
                              '${v.lane}道 ${v.lengthM}米 ${v.weightKg}kg '
                              '${pending.contains(v.id) ? '待传' : '已传'}',
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
        bottomNavigationBar: Padding(
          padding: const EdgeInsets.all(8),
          child: FilledButton(
            key: const ValueKey('confirm-boarding'),
            style: FilledButton.styleFrom(
              minimumSize: const Size(double.infinity, 48),
              tapTargetSize: MaterialTapTargetSize.padded,
            ),
            onPressed: _submit,
            child: const Text('确认登船'),
          ),
        ),
      );
}
