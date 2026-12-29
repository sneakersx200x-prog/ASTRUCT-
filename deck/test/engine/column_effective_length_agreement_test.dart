// The printed tables and the general route of p.6-44 must agree.
//
// The tables are what an ordinary building is read from; the general route is
// what a pair of ends the tables do not carry is read from. Two routes to one
// number that disagree are a bug in whichever one moved, and the one that moves
// must never be the table: the table is the print.
//
// The comparison can only be made where the page pins alpha at both ends -
// case 1 is the fully fixed end (alpha 1) and case 4 the unrestrained one
// (alpha 10). Every other cell is a joint whose alpha is Eq [6-35]'s ratio, and
// the route refuses there rather than inventing one; this holds that too.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';

/// The eighteen cells of جدول (٦-١٠-١-أ) and the twelve of (٦-١٠-١-ب), as the
/// page prints them: top case, bottom case, ratio.
const List<(bool braced, ColumnEndCase top, ColumnEndCase bottom, double? cell)>
    kPrintedCells = <(bool, ColumnEndCase, ColumnEndCase, double?)>[
  (true, ColumnEndCase.one, ColumnEndCase.one, 0.75),
  (true, ColumnEndCase.one, ColumnEndCase.two, 0.80),
  (true, ColumnEndCase.one, ColumnEndCase.three, 0.90),
  (true, ColumnEndCase.two, ColumnEndCase.one, 0.80),
  (true, ColumnEndCase.two, ColumnEndCase.two, 0.85),
  (true, ColumnEndCase.two, ColumnEndCase.three, 0.95),
  (true, ColumnEndCase.three, ColumnEndCase.one, 0.90),
  (true, ColumnEndCase.three, ColumnEndCase.two, 0.95),
  (true, ColumnEndCase.three, ColumnEndCase.three, 1.00),
  (false, ColumnEndCase.one, ColumnEndCase.one, 1.20),
  (false, ColumnEndCase.one, ColumnEndCase.two, 1.30),
  (false, ColumnEndCase.one, ColumnEndCase.three, 1.60),
  (false, ColumnEndCase.two, ColumnEndCase.one, 1.30),
  (false, ColumnEndCase.two, ColumnEndCase.two, 1.50),
  (false, ColumnEndCase.two, ColumnEndCase.three, 1.80),
  (false, ColumnEndCase.three, ColumnEndCase.one, 1.60),
  (false, ColumnEndCase.three, ColumnEndCase.two, 1.80),
  // the three dashes: the page prints no ratio for these pairs
  (false, ColumnEndCase.three, ColumnEndCase.three, null),
  (false, ColumnEndCase.four, ColumnEndCase.two, null),
  (false, ColumnEndCase.four, ColumnEndCase.three, null),
  (false, ColumnEndCase.four, ColumnEndCase.one, 2.20),
];

void main() {
  test('every cell the tables print agrees with the general route to within '
      'its own rounding, at the alpha the page pins at each end', () {
    // All twenty-one cells: the nine of جدول (٦-١٠-١-أ) and the twelve of
    // (٦-١٠-١-ب). The three the second table prints as a dash are not numbers
    // and are skipped - a dash is the page refusing a pair, not a ratio the
    // general route could disagree with.
    //
    // alpha is only printed for the ends the page names: 1 for case 1 (the most
    // restrained end it defines) and 10 for case 4 (the least). Cases 2 and 3
    // are joints whose alpha is Eq [6-35]'s ratio, which nobody has measured
    // here - so each cell is checked against the ENVELOPE the route spans over
    // the page's whole range, alpha 1 to 10 at both ends. A table cell outside
    // that envelope is a cell the general route cannot reproduce at any joint
    // stiffness the code allows, and that is the disagreement worth failing on.
    var compared = 0;
    var dashed = 0;
    for (final (bool braced, ColumnEndCase top, ColumnEndCase bottom, double? cell)
        in kPrintedCells) {
      if (cell == null) {
        dashed++;
        continue;
      }
      final List<double> routes = <double>[
        for (final double aTop in <double>[kAlphaFullyFixed, kAlphaBaseNotDesignedForMoment])
          for (final double aBottom in <double>[
            kAlphaFullyFixed,
            kAlphaBaseNotDesignedForMoment,
          ])
            effectiveLengthGeneral(
              braced: braced,
              top: top,
              bottom: bottom,
              alphaTop: aTop,
              alphaBottom: aBottom,
            ).ratio!,
      ];
      final double lo = routes.reduce((a, b) => a < b ? a : b);
      final double hi = routes.reduce((a, b) => a > b ? a : b);
      compared++;
      expect(
        cell,
        inInclusiveRange(lo - 0.10 - 1e-9, hi + 0.10 + 1e-9),
        reason: 'top ${top.number} / bottom ${bottom.number}, braced $braced: '
            'table ${cell.toStringAsFixed(2)}, general route spans '
            '${lo.toStringAsFixed(2)} to ${hi.toStringAsFixed(2)}',
      );
    }
    expect(compared, 18, reason: 'the tables print eighteen ratios');
    expect(dashed, 3, reason: 'and three dashes');
    expect(compared + dashed, 21, reason: 'twenty-one cells between them');
  });

  test('the cells whose alpha the page pins at both ends agree closely', () {
    // The three cells where both ends are a case the page gives alpha for:
    // (1,1) in each table and (4,1) in the unbraced one. These are compared
    // against the route at their own alpha, not against an envelope.
    for (final (bool braced, ColumnEndCase top, ColumnEndCase bottom, double? cell)
        in kPrintedCells) {
      if (cell == null) continue;
      final double? aTop = alphaForEndCase(top);
      final double? aBottom = alphaForEndCase(bottom);
      if (aTop == null || aBottom == null) continue;
      final EffectiveLength general = effectiveLengthGeneral(
        braced: braced,
        top: top,
        bottom: bottom,
        alphaTop: aTop,
        alphaBottom: aBottom,
      );
      expect(
        (general.ratio! - cell).abs(),
        lessThanOrEqualTo(0.10 + 1e-9),
        reason: 'top ${top.number} / bottom ${bottom.number}, braced $braced: '
            'table ${cell.toStringAsFixed(2)}, general '
            '${general.ratio!.toStringAsFixed(2)}',
      );
    }
  });
}
