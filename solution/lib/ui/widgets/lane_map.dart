import '../../domain/loading_rules.dart';
import '../../state/harbor_controller.dart';
import '../material.dart';

/// Lane occupancy, with a live estimate for the vehicle being typed.
class LaneMap extends StatelessWidget {
  const LaneMap({required this.controller, required this.sailingId, super.key});

  final HarborController controller;
  final String sailingId;

  @override
  Widget build(BuildContext context) {
    final draft = controller.draftFor(sailingId);
    return ListenableBuilder(
      listenable: Listenable.merge([controller, draft.length, draft.lane]),
      builder: (context, _) {
        final onBoard = controller.snapshot.onBoard(sailingId);
        final typed = int.tryParse(draft.length.text.trim());
        final sides = sideWeights(onBoard);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var lane = 1; lane <= laneCount; lane++) ...[
              Text('$lane 道（${isPort(lane) ? '左' : '右'}，限高 ${heightLimitDm(lane)}）'),
              Text('${usedDm(onBoard, lane)}/$laneLengthDm', key: ValueKey('lane-used-$lane')),
              if (typed != null && typed > 0 && draft.lane.value == lane)
                Text(
                  '预估 ${usedAfter(onBoard, lane, typed)}/$laneLengthDm',
                  key: ValueKey('lane-preview-$lane'),
                ),
              LinearProgressIndicator(
                value: (usedDm(onBoard, lane) / laneLengthDm).clamp(0.0, 1.0),
              ),
              const SizedBox(height: 8),
            ],
            Text('左 ${sides.port} kg · 右 ${sides.starboard} kg', key: const ValueKey('side-weights')),
          ],
        );
      },
    );
  }
}
