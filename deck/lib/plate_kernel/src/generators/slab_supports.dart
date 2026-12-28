/// The supports a slab panel actually bears on, taken from the building model's
/// own grid and beam lines.
///
/// A slab drawn on nothing reads as a slab that needs nothing: the top steel
/// over a support means a support, and the plan has to show it. The model holds
/// the beams (`BuildingModel.beamLinesOn(floor)`) and the grid lines they sit
/// on, so the supports are computed from those rather than asked for as a new
/// field.
library;

import 'slab_plate.dart';

/// One beam line as the model states it: which grid line it sits on, the spans
/// it runs over, and how wide it is.
class BeamLineSupport {
  const BeamLineSupport({
    required this.name,
    required this.alongX,
    required this.gridIndex,
    required this.spans,
    this.widthMm = 0,
  });

  final String name;
  final bool alongX;
  final int gridIndex;
  final List<(double, double)> spans;
  final double widthMm;
}

/// The supports under one panel, and the edges that have none.
class PanelSupports {
  const PanelSupports({required this.supports, required this.unsupportedEdges});

  final List<SlabSupport> supports;
  final List<String> unsupportedEdges;

  bool get fullySupported => unsupportedEdges.isEmpty;
}

/// The supports of the panel `[x0,x1] x [y0,y1]` (in metres), from the model's
/// grid lines (metres) and beam lines.
PanelSupports slabSupportsFor({
  required double x0,
  required double x1,
  required double y0,
  required double y1,
  required List<double> xLinesM,
  required List<double> yLinesM,
  required List<BeamLineSupport> lines,
  double toleranceM = 0.001,
}) {
  const mm = 1000.0;
  final supports = <SlabSupport>[];
  final missing = <String>[];

  BeamLineSupport? lineAt({required bool alongX, required double at}) {
    for (final l in lines) {
      if (l.alongX != alongX) continue;
      final grid = alongX ? yLinesM : xLinesM;
      if (l.gridIndex < 0 || l.gridIndex >= grid.length) continue;
      if ((grid[l.gridIndex] - at).abs() > toleranceM) continue;
      return l;
    }
    return null;
  }

  bool covers(BeamLineSupport l, double from, double to) {
    for (final s in l.spans) {
      if (s.$1 <= from + toleranceM && s.$2 >= to - toleranceM) return true;
    }
    return false;
  }

  void edge({
    required String name,
    required bool alongX,
    required double at,
    required double from,
    required double to,
  }) {
    final l = lineAt(alongX: alongX, at: at);
    if (l == null || !covers(l, from, to)) {
      missing.add(name);
      return;
    }
    final w = l.widthMm > 0 ? l.widthMm : 100.0;
    supports.add(alongX
        ? SlabSupport(
            xMm: from * mm,
            yMm: at * mm - w / 2,
            wMm: (to - from) * mm,
            hMm: w,
            label: l.name,
          )
        : SlabSupport(
            xMm: at * mm - w / 2,
            yMm: from * mm,
            wMm: w,
            hMm: (to - from) * mm,
            label: l.name,
          ));
  }

  edge(name: 'bottom', alongX: true, at: y0, from: x0, to: x1);
  edge(name: 'top', alongX: true, at: y1, from: x0, to: x1);
  edge(name: 'left', alongX: false, at: x0, from: y0, to: y1);
  edge(name: 'right', alongX: false, at: x1, from: y0, to: y1);

  return PanelSupports(supports: supports, unsupportedEdges: missing);
}
