// One order, every row: what is asked for, then what is available.
//
// A table whose rows put the pair in different orders cannot be read. The reader
// then guesses per row, and a guess on a comparison is how a number that fails
// is read as a number that passes. This holds the order for every row of a cap,
// and the verdict against it: within means the requirement was the smaller of
// the two, over means it was the larger.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/tools/crack_width.dart';

import 'package:astruct/engine/design/foundation/pile_cap_engine.dart';
import 'package:astruct/engine/input/text/language.dart';

PileCapInput _cap() => PileCapInput(
  exposureWmaxMm: 0.20, // section 2 of table 4-11
        pileCapacityKn: 1500,
        pileCount: 9,
  fcu: 30,
  fy: 420,
  maxAggregateMm: 20,
  lengthMm: 5200,
  widthMm: 4200,
  thicknessMm: 1500,
  coverMm: 75,
  bottomBarMm: 20,
  columnXMm: 600,
  columnYMm: 600,
  columnCentreXMm: 1500,
  columnCentreYMm: 1500,
  puKn: 14000,
  psKn: 9000,
);

void main() {
  tearDown(clearLanguageOverride);

  test('every row that compares two numbers reads within on demand <= capacity',
      () {
    final PileCapResult r = designPileCap(_cap())!;
    final List<String> bad = <String>[];
    var compared = 0;
    for (final CapCheck c in r.checks) {
      final double? demand = c.demand;
      final double? capacity = c.capacity;
      if (demand == null || capacity == null) continue;
      if (c.verdict == CapVerdict.notComputed ||
          c.verdict == CapVerdict.notApplicable) {
        continue;
      }
      compared++;
      final bool within = demand <= capacity + 1e-9;
      if (c.verdict == CapVerdict.withinLimit && !within) {
        bad.add('${c.name}: within but $demand > $capacity');
      }
      if (c.verdict == CapVerdict.overLimit && within) {
        bad.add('${c.name}: over but $demand <= $capacity');
      }
    }
    expect(compared, greaterThan(0), reason: 'the table has comparisons on it');
    expect(bad, isEmpty, reason: bad.join('\n'));
  });

  test('no row passes on a classification without a comparison beside it', () {
    final PileCapResult r = designPileCap(_cap())!;
    final List<String> bad = <String>[
      for (final CapCheck c in r.checks)
        if (c.verdict == CapVerdict.withinLimit && c.capacity == null)
          '${c.name}: within with no capacity',
    ];
    expect(bad, isEmpty, reason: bad.join('\n'));
  });
}
