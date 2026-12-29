import '../../domain/models.dart';
import '../material.dart';

/// A queue or history row. Its height follows the text, never a constant.
class RecordTile extends StatelessWidget {
  const RecordTile(this.boarding, {super.key});

  final Boarding boarding;

  @override
  Widget build(BuildContext context) => Padding(
        key: ValueKey('record-${boarding.id}'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(boarding.plate, style: const TextStyle(fontSize: 16)),
            Text(
              '${boarding.lane} 道 · 长 ${boarding.lengthDm} 分米 · ${boarding.weightKg} kg · '
              '${boarding.pending ? '待传' : '已传'}',
            ),
          ],
        ),
      );
}
