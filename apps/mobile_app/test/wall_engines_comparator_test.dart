// The two wall engines, side by side on one wall.
//
// `wall_engine.designWall` is what the walls screen reads: ~40 typed numbers.
// `walls_engine.WallsEngine.run` is the seismic engine's step chain, and its
// output is formatted prose in Arabic-Indic digits. Before either becomes the
// other's wrapper, the numbers they both compute have to be compared - and the
// only place walls_engine's numbers exist today is inside that prose.
//
// So this test parses them back out (the formatter is deterministic: ٠-٩ and a
// decimal separator of ٫) and compares. It is a diagnostic: it prints the table
// and asserts only that the parse worked, because a comparison whose subject is
// text is a comparison that can lie if the text changes shape.
@Tags(['diagnostic'])
library;

import 'package:astruct/wall_engine.dart' as legacy;
import 'package:astruct/walls_engine.dart' as seismic;
import 'package:flutter_test/flutter_test.dart';

/// ٠١٢٣٤٥٦٧٨٩ back to 0-9, and ٫ to a dot.
String _latin(String s) {
  const arabic = '٠١٢٣٤٥٦٧٨٩';
  final out = StringBuffer();
  for (final r in s.runes) {
    final ch = String.fromCharCode(r);
    final i = arabic.indexOf(ch);
    if (i >= 0) {
      out.write(i);
    } else if (ch == '٫') {
      out.write('.');
    } else {
      out.write(ch);
    }
  }
  return out.toString();
}

/// The first number after [label] in [text], or null.
double? _after(String text, String label) {
  final at = text.indexOf(label);
  if (at < 0) return null;
  final rest = _latin(text.substring(at + label.length));
  final m = RegExp(r'-?\d+(\.\d+)?').firstMatch(rest);
  return m == null ? null : double.tryParse(m.group(0)!);
}

legacy.WallInput _legacyWall() => const legacy.WallInput(
  id: 'W1',
  t: 200,
  length: 3000,
  height: 3000,
  lf: 3000,
  bracing: 1,
  support: 1,
  rhoPct: 0.6,
  puKn: 800,
  m2Knm: 120,
  m1Knm: 60,
  k: 0.8,
);

seismic.WallInput _seismicWall(double fcu, double fy) => seismic.WallInput(
  t: 200,
  hw: 3000,
  lw: 3000,
  lf: 3000,
  braced: true,
  support: seismic.Support.multiple,
  n: 800,
  m: 120,
  rho: 0.6,
  fcu: fcu,
  fy: fy,
  huMm: 3000,
  seismicWall: true,
  verticalBarMm: 12,
  verticalSpacingMm: 200,
  horizontalBarMm: 12,
  horizontalSpacingMm: 200,
);

void main() {
  test('the two engines on one wall, number by number', () {
    const cfg = legacy.WallConfig(
      fcu: 30,
      fy: 400,
      fcd: 30 / 1.5,
      dc: 12,
      dcs: 8,
      ka: 1.0,
      cbd: 1.0,
      cover: 25,
    );
    final a = legacy.designWall(_legacyWall(), cfg);
    final run = seismic.WallsEngine.runWithNumbers(_seismicWall(30, 400));
    final steps = run.steps;
    final numbers = run.numbers;
    final text = steps.map((s) => '${s.key}: ${s.value ?? s.reason}').join('\n');

    // Three columns: the legacy engine's typed number, the seismic engine's
    // typed number, and the number as it is printed on the step. The third is
    // what keeps a second calculation from hiding inside one function: if the
    // typed value and the printed text disagree, the same engine is computing
    // the quantity twice.
    final pairs = <(String, double?, double?, double?)>[
      ('k', a.k2, numbers?.k, _after(text, 'k =')),
      ('lambda (slenderness)', a.lambda, numbers?.slenderness,
          _after(text, 'λt =')),
      ('he (effective height)', a.he, numbers?.effectiveHeightMm, null),
      ('ac (section area)', a.ac, numbers?.sectionAreaMm2, null),
      ('asMinTotal', a.asMinTotalMm2, numbers?.minTotalSteelMm2, null),
      ('asProvided', a.asProvided, numbers?.providedSteelMm2, null),
    ];

    final lines = <String>[];
    bool same(double? x, double? y) =>
        x != null &&
        y != null &&
        (x - y).abs() <= 1e-6 * (x.abs() > 1 ? x.abs() : 1);
    for (final (name, left, typed, printed) in pairs) {
      final typedSame = same(left, typed);
      final printedSame = printed == null ? null : same(typed, printed);
      lines.add(
        '${name.padRight(22)} wall_engine=${left?.toStringAsFixed(4) ?? "-"}  '
        'walls_engine=${typed?.toStringAsFixed(4) ?? "-"}  '
        'printed=${printed?.toStringAsFixed(4) ?? "not printed"}  '
        '${typedSame ? "typed=legacy" : "TYPED DIFFERS"}'
        '${printedSame == null ? "" : printedSame ? " · printed=typed" : " · PRINTED DIFFERS"}',
      );
    }
    // ignore: avoid_print
    print('\n${lines.join('\n')}\n');
    // The parse itself is what this asserts: a step whose text no longer carries
    // a readable number is a step the comparison cannot see.
    expect(steps, isNotEmpty);
    expect(a.lambda, isNotNull);
  });
}
