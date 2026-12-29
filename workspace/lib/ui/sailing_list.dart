import '../data/store.dart';
import 'material.dart';

class SailingList extends StatelessWidget {
  const SailingList({required this.store, required this.onSelect, this.selected, super.key});

  final HarborStore store;
  final ValueChanged<String> onSelect;
  final String? selected;

  @override
  Widget build(BuildContext context) {
    final sailings = store.sailings();
    return ListView.builder(
      itemCount: sailings.length,
      itemBuilder: (context, index) {
        final sailing = sailings[index];
        return ListTile(
          key: ValueKey('sailing-${sailing.id}'),
          minTileHeight: 56,
          selected: sailing.id == selected,
          title: Text(sailing.title),
          subtitle: Text('${sailing.id} · ${sailing.departure.replaceFirst('T', ' ')}'),
          onTap: () => onSelect(sailing.id),
        );
      },
    );
  }
}
