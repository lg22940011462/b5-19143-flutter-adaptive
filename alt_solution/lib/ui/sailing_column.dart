import 'material.dart';
import 'session.dart';

class SailingColumn extends StatelessWidget {
  const SailingColumn({required this.session, super.key});

  final FerrySession session;

  @override
  Widget build(BuildContext context) {
    final sailings = session.repository.snapshot.sailings;
    return Material(
      key: const ValueKey('pane-list'),
      child: FocusTraversalGroup(
        child: SafeArea(
          child: ListView(
            children: [
              for (final sailing in sailings)
                InkWell(
                  key: ValueKey('sailing-${sailing.id}'),
                  onTap: () => session.open(sailing.id),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 56),
                    padding: const EdgeInsets.all(12),
                    color: sailing.id == session.selected.value
                        ? Theme.of(context).colorScheme.secondaryContainer
                        : null,
                    child: Text('${sailing.title}\n${sailing.id} · ${sailing.departure}'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
