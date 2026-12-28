// The wall's thickness sentence and the verdict under it are one comparison.
//
// The sentence printed a fixed '>=' whatever the wall was, so a wall under its
// gate read "t >= 300" under "the simplified method is not allowed". The two
// numbers and the sign now come from one value, and this holds them together.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/walls/walls_engine.dart';

/// A wall from a real design: 3.0 m clear height, 4.0 m long, 250 mm thick,
/// braced at both ends, carrying 500 kN with 40 kNm - and thinner than the gate
/// the clause sets on the simplified method, which is the case that printed the
/// wrong sign.
WallInput _wall({double t = 250}) => WallInput(
  t: t,
  hw: 3000,
  lw: 4000,
  lf: 3600,
  braced: true,
  support: Support.multiple,
  n: 500,
  m: 40,
  rho: 0.5,
  fcu: 30,
  fy: 420,
);

String? _methodLine(WallInput i) => WallsEngine.run(i)
    .firstWhere((StepValue s) => s.key == 'method')
    .value;

final RegExp _tSentence = RegExp(r'ج\) t = ([٠-٩0-9٫.]+) ([≥<]) ([٠-٩0-9٫.]+) مم');

void main() {
  test('a wall under its gate prints the sign that fails', () {
    final String? line = _methodLine(_wall(t: 100));
    final RegExpMatch? m = _tSentence.firstMatch(line ?? '');
    expect(m, isNotNull, reason: 'the thickness sentence is on the row: $line');
    expect(m!.group(2), '<',
        reason: 'the wall is thinner than its gate, and the row says so');
    expect(line, contains('مش مسموحة'),
        reason: 'the verdict agrees with the sign');
  });

  test('a wall over its gate prints the sign that holds', () {
    final String? line = _methodLine(_wall(t: 300));
    final RegExpMatch? m = _tSentence.firstMatch(line ?? '');
    expect(m, isNotNull, reason: 'the thickness sentence is on the row: $line');
    expect(m!.group(2), '≥');
  });
}
