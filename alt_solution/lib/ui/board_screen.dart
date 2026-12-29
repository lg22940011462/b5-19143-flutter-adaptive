import 'check_in_panel.dart';
import 'material.dart';
import 'sailing_column.dart';
import 'session.dart';

/// Picks an arrangement for the window. The list and the check-in panel carry
/// GlobalKeys, so their State moves between arrangements instead of being
/// rebuilt.
class BoardScreen extends StatefulWidget {
  const BoardScreen({required this.session, super.key});

  final FerrySession session;

  @override
  State<BoardScreen> createState() => _BoardScreenState();
}

class _BoardScreenState extends State<BoardScreen> {
  final GlobalKey _listKey = GlobalKey();
  final GlobalKey _panelKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final media = MediaQuery.of(context);
    final size = media.size;
    final single = size.width < 600;
    final hinges = DisplayFeatureSubScreen.avoidBounds(media).toList();
    final hinge = hinges.isEmpty ? null : hinges.first;

    return ListenableBuilder(
      listenable: Listenable.merge([session.selected, session.revision]),
      builder: (context, _) {
        final sailings = session.repository.snapshot.sailings;
        final selected = session.selected.value;
        final known = sailings.any((s) => s.id == selected);

        final list = KeyedSubtree(
          key: _listKey,
          child: SailingColumn(session: session),
        );
        Widget panel({required bool back, required double? laneWidth, required bool inlineLanes}) {
          if (!known) {
            return const Material(
              key: ValueKey('pane-detail'),
              child: Center(child: Text('请选择班次')),
            );
          }
          return CheckInPanel(
            key: _panelKey,
            session: session,
            sailingId: selected!,
            showBack: back,
            laneWidth: laneWidth,
            inlineLanes: inlineLanes,
          );
        }

        final Widget body;
        if (single) {
          body = DisplayFeatureSubScreen(
            anchorPoint: Offset.zero,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Offstage(offstage: known, child: list),
                if (known) panel(back: true, laneWidth: null, inlineLanes: true),
              ],
            ),
          );
        } else if (hinge != null) {
          // Entry goes left of a vertical hinge's partner, or above a
          // horizontal hinge where the keyboard cannot cover it.
          final horizontal = hinge.width >= size.width;
          final first = Offset.zero;
          final last = Offset(size.width, size.height);
          body = Stack(
            children: [
              DisplayFeatureSubScreen(
                anchorPoint: horizontal ? last : first,
                child: _AboveKeyboard(child: list),
              ),
              DisplayFeatureSubScreen(
                anchorPoint: horizontal ? first : last,
                child: _AboveKeyboard(
                  child: panel(back: false, laneWidth: null, inlineLanes: true),
                ),
              ),
            ],
          );
        } else {
          final wide = size.width >= 840;
          body = Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(width: wide ? 250 : 240, child: list),
              Expanded(
                child: panel(
                  back: false,
                  laneWidth: wide ? (size.width * 0.28).clamp(250.0, 380.0) : null,
                  inlineLanes: !wide,
                ),
              ),
            ],
          );
        }

        return PopScope<void>(
          canPop: !(single && known),
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) session.open(null);
          },
          child: Scaffold(
            // Around a hinge each half subtracts its own share of the keyboard.
            resizeToAvoidBottomInset: single || hinge == null,
            body: body,
          ),
        );
      },
    );
  }
}

class _AboveKeyboard extends StatelessWidget {
  const _AboveKeyboard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: child,
      );
}
