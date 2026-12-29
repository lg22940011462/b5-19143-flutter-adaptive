/// Pane geometry in screen coordinates, derived from size, display features
/// and keyboard inset.
library;

import 'dart:math' as math;
import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import '../material.dart';

enum PaneMode { single, dual, triple }

const double dualBreakpoint = 600;
const double tripleBreakpoint = 840;

/// The hinge or fold that splits the screen in two, if there is one.
Rect? separatingBounds(List<DisplayFeature> features, Size size) {
  for (final f in features) {
    final splits = f.type == DisplayFeatureType.hinge || f.type == DisplayFeatureType.fold;
    final visible =
        f.bounds.shortestSide > 0 || f.state == DisplayFeatureState.postureHalfOpened;
    final spans = f.bounds.height >= size.height || f.bounds.width >= size.width;
    if (splits && visible && spans) return f.bounds;
  }
  return null;
}

PaneMode paneModeOf(MediaQueryData media) {
  if (media.size.width < dualBreakpoint) return PaneMode.single;
  if (separatingBounds(media.displayFeatures, media.size) != null) return PaneMode.dual;
  return media.size.width < tripleBreakpoint ? PaneMode.dual : PaneMode.triple;
}

class PanePlan {
  const PanePlan(this.mode, {required this.list, required this.detail, this.lanes});

  final PaneMode mode;
  final Rect list;
  final Rect detail;
  final Rect? lanes;

  static PanePlan of(MediaQueryData media) {
    final size = media.size;
    final width = size.width;
    final height = size.height;
    final bottom = height - media.viewInsets.bottom;
    Rect area(double left, double top, double right, double low) =>
        Rect.fromLTRB(left, top, right, math.max(top, math.min(low, bottom)));

    final mode = paneModeOf(media);
    final hinge = separatingBounds(media.displayFeatures, size);
    if (hinge != null) {
      final horizontal = hinge.width >= width;
      if (mode == PaneMode.single) {
        final only = horizontal
            ? area(0, 0, width, hinge.top)
            : (hinge.left >= width - hinge.right
                ? area(0, 0, hinge.left, height)
                : area(hinge.right, 0, width, height));
        return PanePlan(mode, list: only, detail: only);
      }
      // Horizontal hinge: entry on the upper screen, clear of the keyboard.
      return horizontal
          ? PanePlan(mode,
              detail: area(0, 0, width, hinge.top),
              list: area(0, hinge.bottom, width, height))
          : PanePlan(mode,
              list: area(0, 0, hinge.left, height),
              detail: area(hinge.right, 0, width, height));
    }

    switch (mode) {
      case PaneMode.single:
        final only = area(0, 0, width, height);
        return PanePlan(mode, list: only, detail: only);
      case PaneMode.dual:
        final list = (width * 0.38).clamp(220.0, 320.0);
        return PanePlan(mode,
            list: area(0, 0, list, height), detail: area(list, 0, width, height));
      case PaneMode.triple:
        const list = 240.0;
        final lanes = (width * 0.3).clamp(252.0, 400.0);
        return PanePlan(mode,
            list: area(0, 0, list, height),
            detail: area(list, 0, width - lanes, height),
            lanes: area(width - lanes, 0, width, height));
    }
  }
}
