import '../../state/harbor_controller.dart';
import '../material.dart';
import '../widgets/detail_pane.dart';
import '../widgets/lane_map.dart';
import '../widgets/sailing_list.dart';
import 'pane_layout.dart';

/// One Stack for every window shape. Pane slots keep their keys, so a layout
/// change moves existing elements and keeps scroll offsets and focus.
class AdaptiveShell extends StatelessWidget {
  const AdaptiveShell({required this.controller, super.key});

  final HarborController controller;

  @override
  Widget build(BuildContext context) => Scaffold(
        // PanePlan subtracts the keyboard from each pane itself.
        resizeToAvoidBottomInset: false,
        body: ListenableBuilder(listenable: controller, builder: _panes),
      );

  Widget _panes(BuildContext context, Widget? _) {
    if (!controller.ready) return const SizedBox.shrink();
    final plan = PanePlan.of(MediaQuery.of(context));
    final single = plan.mode == PaneMode.single;
    final selected = controller.selectedId;
    final known = controller.snapshot.sailings.any((s) => s.id == selected);
    final showDetail = !single || known;

    Widget slot(String name, Rect rect, Widget child, {bool offstage = false}) =>
        Positioned.fromRect(
          key: ValueKey('slot-$name'),
          rect: rect,
          child: Offstage(
            offstage: offstage,
            child: Material(
              key: ValueKey('pane-$name'),
              // Tab stays inside a pane instead of jumping across columns.
              child: FocusTraversalGroup(child: ClipRect(child: SafeArea(child: child))),
            ),
          ),
        );

    return Stack(
      children: [
        slot('list', plan.list, SailingList(controller: controller),
            offstage: single && known),
        if (showDetail)
          slot(
            'detail',
            plan.detail,
            known
                ? DetailPane(
                    controller: controller,
                    sailingId: selected!,
                    showBack: single,
                    showLanes: plan.mode != PaneMode.triple,
                  )
                : const Center(child: Text('请选择班次')),
          ),
        if (plan.lanes case final lanes?)
          slot(
            'lanes',
            lanes,
            known
                ? SingleChildScrollView(
                    padding: const EdgeInsets.all(12),
                    child: LaneMap(controller: controller, sailingId: selected!),
                  )
                : const Center(child: Text('车道占用')),
          ),
      ],
    );
  }
}
