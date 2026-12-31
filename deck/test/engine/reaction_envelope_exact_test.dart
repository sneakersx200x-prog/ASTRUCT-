// The column's axial envelope is the largest reaction any load pattern gives it,
// on a line of any length.
//
// It was enumerated up to eight spans - `1 << (n > 8 ? 8 : n)` with every span
// past the seventh reading the seventh's bit - so on a line of nine or more
// spans the pattern "this span loaded, the next one empty" was never solved.
// Measured against a full enumeration: 10.97 % short at the ninth support of a
// nine-span line, 16.53 % short at the tenth of a twelve-span one. A column
// designed on less than the line delivers to it is the one direction that is not
// allowed to be wrong.
//
// The envelope is read off the influence of each span now: a support reaction is
// linear in the load, so the largest it can reach is the sum of the positive
// influences of every span, and the largest of the other sign is the sum of the
// negative ones. This test holds it to a full enumeration, which is the only
// reference that cannot be wrong in the same way.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/continuous_beam.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';

const double _w = 30.0;
const double _span = 5.0;

BeamLine _line(int n) => BeamLine(
  name: 'X1',
  axis: 'X',
  beams: <BeamNode>[
    for (int i = 0; i < n; i++)
      BeamNode(
        id: 'X1-$i',
        axis: 'X',
        startM: i * _span,
        spanM: _span,
        tributaryWidthM: _span,
        lineLoadKNm: _w,
      ),
  ],
);

/// Every pattern, solved. Slow on purpose: this is the reference.
List<double> _byEnumeration(int n) {
  final List<double> best = List<double>.filled(n + 1, 0);
  for (int c = 0; c < (1 << n); c++) {
    final List<BeamSpan> spans = <BeamSpan>[
      for (int i = 0; i < n; i++)
        BeamSpan(lengthM: _span, wKnm: ((c >> i) & 1) == 1 ? _w : 0.0),
    ];
    final List<double> r = ContinuousBeam(spans).solve().reactions;
    for (int i = 0; i <= n; i++) {
      if (r[i].abs() > best[i]) best[i] = r[i].abs();
    }
  }
  return best;
}

void main() {
  for (final int n in <int>[3, 8, 9, 12]) {
    test('a $n-span line: the envelope is the full enumeration, support by '
        'support', () {
      final List<double> envelope = reactionEnvelope(_line(n), _w);
      final List<double> truth = _byEnumeration(n);
      final List<String> rows = <String>[
        for (int i = 0; i <= n; i++)
          'support $i: envelope ${envelope[i].toStringAsFixed(2)}, '
              'enumeration ${truth[i].toStringAsFixed(2)}',
      ];
      for (int i = 0; i <= n; i++) {
        expect(
          envelope[i],
          closeTo(truth[i], 1e-9),
          reason: 'a $n-span line, ${rows.join(' · ')}',
        );
      }
      // The envelope may never be above the truth either: a column sized on a
      // reaction no pattern produces is the other defect, and it hides here.
      // The truth is the enumeration above, so the equality at 1e-9 already
      // says both directions; the uniform case is checked as a floor.
      final List<BeamSpan> loaded = <BeamSpan>[
        for (int i = 0; i < n; i++) BeamSpan(lengthM: _span, wKnm: _w),
      ];
      final List<double> uniform = ContinuousBeam(loaded).solve().reactions;
      for (int i = 0; i <= n; i++) {
        expect(
          envelope[i],
          greaterThanOrEqualTo(uniform[i].abs() - 1e-9),
          reason: 'the envelope is below the all-spans-loaded reaction at '
              'support $i',
        );
      }
    });
  }

  test('nine spans is where the old cap stopped being the envelope', () {
    // The support the old code was shortest at, kept as a named case so the
    // regression has a number and not only a comparison.
    final List<double> envelope = reactionEnvelope(_line(9), _w);
    expect(envelope[8], closeTo(182.84, 0.01));
    expect(
      envelope[7],
      closeTo(174.43, 0.01),
      reason: 'the old cap read 158.3 here',
    );
  });
}
