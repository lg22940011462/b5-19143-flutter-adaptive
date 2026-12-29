import '../../state/harbor_controller.dart';
import '../material.dart';

class SailingList extends StatelessWidget {
  const SailingList({required this.controller, super.key});

  final HarborController controller;

  @override
  Widget build(BuildContext context) {
    final sailings = controller.snapshot.sailings;
    return ListView.builder(
      key: const PageStorageKey<String>('sailing-list'),
      itemCount: sailings.length,
      itemBuilder: (context, index) {
        final sailing = sailings[index];
        return ListTile(
          key: ValueKey('sailing-${sailing.id}'),
          minTileHeight: 56,
          selected: sailing.id == controller.selectedId,
          title: Text(sailing.title),
          subtitle: Text('${sailing.id} · ${sailing.departure.replaceFirst('T', ' ')}'),
          onTap: () => controller.select(sailing.id),
        );
      },
    );
  }
}
