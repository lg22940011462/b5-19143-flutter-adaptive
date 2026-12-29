import '../../data/outbox.dart';
import '../../data/store.dart';
import '../detail_page.dart';
import '../material.dart';
import '../sailing_list.dart';

class AdaptiveShell extends StatelessWidget {
  const AdaptiveShell({
    required this.store,
    required this.outbox,
    this.initialSailing,
    super.key,
  });

  final HarborStore store;
  final Outbox outbox;
  final String? initialSailing;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.sizeOf(context).width < 600) {
      return _PhoneShell(store: store, outbox: outbox, initialSailing: initialSailing);
    }
    return _TabletShell(store: store, outbox: outbox);
  }
}

class _PhoneShell extends StatefulWidget {
  const _PhoneShell({required this.store, required this.outbox, this.initialSailing});

  final HarborStore store;
  final Outbox outbox;
  final String? initialSailing;

  @override
  State<_PhoneShell> createState() => _PhoneShellState();
}

class _PhoneShellState extends State<_PhoneShell> {
  final GlobalKey<NavigatorState> _navigator = GlobalKey<NavigatorState>();

  Route<void> _list() => MaterialPageRoute<void>(
        builder: (context) => Material(
          key: const ValueKey('pane-list'),
          child: Scaffold(
            appBar: AppBar(title: const Text('今日班次')),
            body: SailingList(store: widget.store, onSelect: (id) => _navigator.currentState!.push(_detail(id))),
          ),
        ),
      );

  Route<void> _detail(String id) => MaterialPageRoute<void>(
        settings: RouteSettings(name: '/sailing/$id'),
        builder: (context) => Material(
          key: const ValueKey('pane-detail'),
          child: DetailPage(store: widget.store, outbox: widget.outbox, sailingId: id),
        ),
      );

  @override
  Widget build(BuildContext context) => NavigatorPopHandler<Object?>(
        onPopWithResult: (_) => _navigator.currentState!.pop(),
        child: Navigator(
          key: _navigator,
          onGenerateInitialRoutes: (_, _) => [
            _list(),
            if (widget.initialSailing case final id?) _detail(id),
          ],
          onGenerateRoute: (_) => _list(),
        ),
      );
}

class _TabletShell extends StatefulWidget {
  const _TabletShell({required this.store, required this.outbox});

  final HarborStore store;
  final Outbox outbox;

  @override
  State<_TabletShell> createState() => _TabletShellState();
}

class _TabletShellState extends State<_TabletShell> {
  String? _selected;

  @override
  Widget build(BuildContext context) => Scaffold(
        resizeToAvoidBottomInset: false,
        body: Row(
          children: [
            Expanded(
              child: Material(
                key: const ValueKey('pane-list'),
                child: SafeArea(
                  child: SailingList(
                    store: widget.store,
                    selected: _selected,
                    onSelect: (id) => setState(() => _selected = id),
                  ),
                ),
              ),
            ),
            const VerticalDivider(width: 1),
            Expanded(
              child: Material(
                key: const ValueKey('pane-detail'),
                child: _selected == null
                    ? const Center(child: Text('请选择班次'))
                    : DetailPage(
                        key: ValueKey(_selected),
                        store: widget.store,
                        outbox: widget.outbox,
                        sailingId: _selected!,
                      ),
              ),
            ),
          ],
        ),
      );
}
