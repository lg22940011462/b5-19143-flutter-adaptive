import 'vehicle.dart';

const int laneCount = 4;
const int laneLengthDm = 420;
const int spacingDm = 5;
const int maxSideDiffKg = 8000;

int heightLimitDm(int lane) => lane <= 2 ? 42 : 21;

/// Lanes 1 and 3 are port (left), 2 and 4 starboard (right).
bool isPort(int lane) => lane.isOdd;

int usedDm(Iterable<Vehicle> onBoard, int lane) {
  final lengths = [
    for (final v in onBoard)
      if (v.lane == lane) v.lengthDm,
  ];
  if (lengths.isEmpty) return 0;
  return lengths.reduce((a, b) => a + b) + spacingDm * (lengths.length - 1);
}

String? rejectionReason(Iterable<Vehicle> onBoard, Vehicle next) {
  final limit = heightLimitDm(next.lane);
  if (next.heightDm > limit) {
    return '车高 ${next.heightDm} 分米超过 ${next.lane} 道限高 $limit 分米，请改派其他车道';
  }
  final used = usedDm(onBoard, next.lane);
  final after = used == 0 ? next.lengthDm : used + spacingDm + next.lengthDm;
  if (after > laneLengthDm) {
    return '${next.lane} 道装入后占用 $after 分米，超过 $laneLengthDm 分米，请改派其他车道';
  }
  var balance = isPort(next.lane) ? next.weightKg : -next.weightKg;
  for (final v in onBoard) {
    balance += isPort(v.lane) ? v.weightKg : -v.weightKg;
  }
  if (balance.abs() > maxSideDiffKg) {
    return '左右重差将达 ${balance.abs()} kg，超过 $maxSideDiffKg kg，请改派另一侧车道';
  }
  return null;
}
