import '../../state/harbor_controller.dart';
import '../material.dart';
import 'entry_form.dart';
import 'lane_map.dart';
import 'record_tile.dart';

/// Header, form, queue and history in one lazy scroll view, so large text and
/// short windows scroll instead of overflowing.
class DetailPane extends StatelessWidget {
  const DetailPane({
    required this.controller,
    required this.sailingId,
    required this.showBack,
    required this.showLanes,
    super.key,
  });

  final HarborController controller;
  final String sailingId;
  final bool showBack;
  final bool showLanes;

  @override
  Widget build(BuildContext context) {
    final records = controller.snapshot.onBoard(sailingId);
    final pending = controller.snapshot.outbox.length;
    return CustomScrollView(
      key: PageStorageKey<String>('detail-$sailingId'),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.all(12),
          sliver: SliverToBoxAdapter(
            child: Column(
              key: ValueKey('form-$sailingId'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    if (showBack)
                      IconButton(
                        key: const ValueKey('back-to-list'),
                        tooltip: '返回班次列表',
                        icon: const Icon(Icons.arrow_back),
                        onPressed: () => controller.select(null),
                      ),
                    Expanded(
                      child: Text(
                        '班次 $sailingId',
                        key: const ValueKey('detail-title'),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                  ],
                ),
                EntryForm(controller: controller, sailingId: sailingId),
                if (showLanes) ...[
                  const SizedBox(height: 8),
                  LaneMap(controller: controller, sailingId: sailingId),
                ],
                const SizedBox(height: 8),
                Wrap(
                  spacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text('待传 $pending', key: const ValueKey('pending-count')),
                    OutlinedButton(
                      key: const ValueKey('sync-now'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(96, 48),
                        tapTargetSize: MaterialTapTargetSize.padded,
                      ),
                      onPressed: controller.sync,
                      child: const Text('立即补传'),
                    ),
                    Text('记录 ${records.length} 条', key: const ValueKey('record-count')),
                  ],
                ),
              ],
            ),
          ),
        ),
        SliverList.builder(
          itemCount: records.length,
          itemBuilder: (context, index) => RecordTile(records[index]),
        ),
      ],
    );
  }
}
