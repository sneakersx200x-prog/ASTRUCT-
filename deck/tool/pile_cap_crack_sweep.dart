// Before/after sweep of the pile cap's crack numbers.
//
// The app designs one cap at a time (the quantity board takes a single
// `pileCap`), so "every cap in the building" is a sweep over the positions and
// pile counts the engine supports, with loads that cover the range a cap is
// asked for. Printed: the steel stress on the cracked section, the crack width,
// the crack steel, and what was provided against it.
import 'package:astruct/engine/design/foundation/pile_cap_engine.dart';

const ninePiles = [
  (0.15, 0.15),
  (0.5, 0.15),
  (0.85, 0.15),
  (0.15, 0.5),
  (0.5, 0.5),
  (0.85, 0.5),
  (0.15, 0.85),
  (0.5, 0.85),
  (0.85, 0.85),
];

const fourPiles = [
  (0.15, 0.15),
  (0.85, 0.15),
  (0.15, 0.85),
  (0.85, 0.85),
];

PileCapInput cap({
  required int columnType,
  required int pileCount,
  required double puKn,
  double thicknessMm = 1500,
  double bottomBarMm = 20,
}) => PileCapInput(
  fcu: 30,
  fy: 420,
  maxAggregateMm: 20,
  columnType: columnType,
  puKn: puKn,
  thicknessMm: thicknessMm,
  bottomBarMm: bottomBarMm,
  exposureWmaxMm: 0.20,
  pileCount: pileCount,
  pileFractions: pileCount == 4 ? fourPiles : ninePiles,
);

void main() {
  final cases = <(String, PileCapInput)>[
    for (final t in [1, 2, 3])
      for (final pu in [4000.0, 6000.0, 9000.0])
        ('col$t/9 piles/Pu ${pu.toInt()}', cap(columnType: t, pileCount: 9, puKn: pu)),
    for (final t in [1, 3])
      for (final pu in [3000.0, 4500.0])
        ('col$t/4 piles/Pu ${pu.toInt()}', cap(columnType: t, pileCount: 4, puKn: pu)),
    ('col1/9 piles/Pu 6000/t1800', cap(columnType: 1, pileCount: 9, puKn: 6000, thicknessMm: 1800)),
    ('col1/9 piles/Pu 6000/phi25', cap(columnType: 1, pileCount: 9, puKn: 6000, bottomBarMm: 25)),
    // Cases that put the punching check near its limit, so a change to it
    // shows as a verdict and not only as a ratio.
    ('col1/9 piles/Pu 9000/t1000', cap(columnType: 1, pileCount: 9, puKn: 9000, thicknessMm: 1000)),
    ('col1/9 piles/Pu 12000/t1000', cap(columnType: 1, pileCount: 9, puKn: 12000, thicknessMm: 1000)),
    ('col1/9 piles/Pu 12000/t1500', cap(columnType: 1, pileCount: 9, puKn: 12000)),
    ('col3/9 piles/Pu 12000/t1000', cap(columnType: 3, pileCount: 9, puKn: 12000, thicknessMm: 1000)),
  ];

  print('cap | fs MPa | wk mm | wMax mm | ratio | AsCrack x/y mm2 | As provided mm2/m | bars | qCup | qUp | pRatio | qCupPile | pPileRatio');
  for (final (label, input) in cases) {
    final d = PileCapDesign.tryFrom(input);
    if (d == null) {
      print('$label | NO DESIGN: ${input.missing.join(", ")}');
      continue;
    }
    print(
      '$label | ${d.fs.toStringAsFixed(1)} | ${d.wk.toStringAsFixed(3)} | '
      '${input.exposureWmaxMm} | ${d.crackRatio.toStringAsFixed(3)} | '
      '${d.asCrackX.toStringAsFixed(0)}/${d.asCrackY.toStringAsFixed(0)} | '
      '${d.asPerMetre.toStringAsFixed(0)} | ${d.barsX} | '
      '${d.qCup.toStringAsFixed(3)} | ${d.qUpColumnStress.toStringAsFixed(3)} | '
      '${d.punchingRatio.toStringAsFixed(3)} | '
      '${d.qCupPile.toStringAsFixed(3)} | '
      '${d.pilePunchingRatio.toStringAsFixed(3)}',
    );
  }
}
