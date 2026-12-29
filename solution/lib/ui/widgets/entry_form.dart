import '../../domain/loading_rules.dart';
import '../../state/harbor_controller.dart';
import '../material.dart';

class EntryForm extends StatelessWidget {
  const EntryForm({required this.controller, required this.sailingId, super.key});

  final HarborController controller;
  final String sailingId;

  @override
  Widget build(BuildContext context) {
    final draft = controller.draftFor(sailingId);
    Widget field(String key, String label, TextEditingController text, {bool number = true}) =>
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: TextField(
            key: ValueKey(key),
            controller: text,
            keyboardType: number ? TextInputType.number : TextInputType.text,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => controller.submit(sailingId),
            decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        field('plate-field', '车牌', draft.plate, number: false),
        field('length-field', '车长（分米）', draft.length),
        field('height-field', '车高（分米）', draft.height),
        field('weight-field', '车重（kg）', draft.weight),
        const SizedBox(height: 8),
        ValueListenableBuilder<int>(
          valueListenable: draft.lane,
          builder: (context, selected, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
                        backgroundColor: lane == selected
                            ? Theme.of(context).colorScheme.secondaryContainer
                            : null,
                      ),
                      onPressed: () => draft.lane.value = lane,
                      child: Text('$lane 道'),
                    ),
                ],
              ),
              Text('已选 $selected 道', key: const ValueKey('selected-lane')),
            ],
          ),
        ),
        const SizedBox(height: 8),
        FilledButton(
          key: const ValueKey('confirm-boarding'),
          style: FilledButton.styleFrom(
            minimumSize: const Size(48, 48),
            tapTargetSize: MaterialTapTargetSize.padded,
          ),
          onPressed: () => controller.submit(sailingId),
          child: const Text('确认登船'),
        ),
        const SizedBox(height: 8),
        Text(controller.message, key: const ValueKey('boarding-message')),
      ],
    );
  }
}
