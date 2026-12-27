import 'package:astruct/engine/design/foundation/pile_cap_engine.dart';
import 'package:astruct/engine/design/slab/flat_slab.dart';
import 'package:astruct/engine/input/text/l10n.dart';

const nine = [
  (0.15, 0.15), (0.5, 0.15), (0.85, 0.15),
  (0.15, 0.5), (0.5, 0.5), (0.85, 0.5),
  (0.15, 0.85), (0.5, 0.85), (0.85, 0.85),
];

void main() {
  final cap = PileCapInput(
    fcu: 30, fy: 420, maxAggregateMm: 20, puKn: 6000,
    pileCount: 9, pileFractions: nine, exposureWmaxMm: 0.2,
  );
  final r = designPileCap(cap)!;
  print('=== CAP ===');
  for (final c in r.checks) {
    print('[${c.name}] ${c.note ?? ""}');
  }
  final slab = FlatSlabInput(
    spanXM: 6, spanYM: 5, thicknessMm: 200, coverMm: 25, barDiaMm: 12,
    columnXmm: 400, columnYmm: 800, columnReactionKn: 300, fcu: 30, fy: 420,
    panelsX: 3, panelsY: 3, liveLoadKnm2: 6.5, deadLoadKnm2: 4,
    adjacentSpanDiff: 0.05, nonAdjacentSpanDiff: 0.05, edgeBayM: 4, interiorBayM: 5,
  );
  final sr = flatSlabDesign(slab);
  print('=== SLAB ===');
  for (final c in sr.checks) {
    print('[${c.nameEn}] ${c.note()}');
  }
}
