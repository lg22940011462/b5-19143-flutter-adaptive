/// Loading rules. Every layout calls these functions; none re-implements them.
library;

import 'models.dart';

const int laneCount = 4;
const int laneLengthDm = 420;
const int spacingDm = 5;
const int maxSideDiffKg = 8000;

int heightLimitDm(int lane) => lane <= 2 ? 42 : 21;

/// Lanes 1 and 3 are on the port (left) side, 2 and 4 on starboard (right).
bool isPort(int lane) => lane.isOdd;

/// Occupied length: vehicle lengths plus one gap between neighbours.
int usedDm(Iterable<Boarding> onBoard, int lane) {
  var total = 0;
  var count = 0;
  for (final b in onBoard) {
    if (b.lane != lane) continue;
    total += b.lengthDm;
    count++;
  }
  return count == 0 ? 0 : total + spacingDm * (count - 1);
}

int usedAfter(Iterable<Boarding> onBoard, int lane, int lengthDm) {
  final used = usedDm(onBoard, lane);
  return used == 0 ? lengthDm : used + spacingDm + lengthDm;
}

({int port, int starboard}) sideWeights(Iterable<Boarding> onBoard) {
  var port = 0;
  var starboard = 0;
  for (final b in onBoard) {
    if (isPort(b.lane)) {
      port += b.weightKg;
    } else {
      starboard += b.weightKg;
    }
  }
  return (port: port, starboard: starboard);
}

/// Returns null when the vehicle may board, otherwise the reason to show.
String? rejectionReason(
  Iterable<Boarding> onBoard, {
  required int lane,
  required int lengthDm,
  required int heightDm,
  required int weightKg,
}) {
  final limit = heightLimitDm(lane);
  if (heightDm > limit) {
    return '车高 $heightDm 分米超过 $lane 道限高 $limit 分米，请改派其他车道';
  }
  final after = usedAfter(onBoard, lane, lengthDm);
  if (after > laneLengthDm) {
    return '$lane 道装入后占用 $after 分米，超过 $laneLengthDm 分米，请改派其他车道';
  }
  final sides = sideWeights(onBoard);
  final diff = (sides.port +
          (isPort(lane) ? weightKg : 0) -
          sides.starboard -
          (isPort(lane) ? 0 : weightKg))
      .abs();
  if (diff > maxSideDiffKg) {
    return '左右重差将达 $diff kg，超过 $maxSideDiffKg kg，请改派另一侧车道';
  }
  return null;
}
