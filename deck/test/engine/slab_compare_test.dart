// One slab panel, printed field by field, so the two engines can be compared by
// numbers instead of by opinion.
//
// The deck's slab engine was ported on its own and nobody had compared it
// number by number. A five metre span beside twelve metres is a one-way panel
// (ratio 2.4), so it is designed rather than waved through as two-way; the
// three continuity cases are the simply supported, one-end-continuous and
// both-ends-continuous rows.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/slab/slab_engine.dart';

void main() {
  test('print one panel', () {
    for (final int cont in <int>[0, 1, 2]) {
      final p = designOneWayPanel(
        spanM: 5.0,
        otherSpanM: 12.0,
        wu: 12.0,
        fcu: 30,
        fy: 400,
        thickness: 120,
        cover: 20,
        barDiameter: 12,
        continuity: cont,
      );
      final parts = <String>[
        'cont=$cont',
        'ratio=${p.ratio.toStringAsFixed(3)}',
        'twoWay=${p.ratio < 2}',
        'minReq=${p.minThickness.requiredMm.toStringAsFixed(1)}',
        'mPos=${p.mPos.toStringAsFixed(2)}',
        'mNeg=${p.mNeg.toStringAsFixed(2)}',
        'asPos=${p.asPos.toStringAsFixed(1)}',
        'asNeg=${p.asNeg.toStringAsFixed(1)}',
        'asMin=${p.asMinPerMetreMm2.toStringAsFixed(1)}',
        'muLim=${p.muLim.toStringAsFixed(2)}',
        'q=${p.q.toStringAsFixed(3)}',
        'qcu=${p.qcu.toStringAsFixed(3)}',
        'applicable=${p.applicable}',
        'waiver=${p.waiverApplies}',
      ];
      // ignore: avoid_print
      print('SLAB ${parts.join(" ")}');
      // ignore: avoid_print
      print('SLAB note=${p.note}');
    }
  });
}
