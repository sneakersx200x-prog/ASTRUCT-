import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

/// A guard on the one thing a shop drawing must never do: print a number that
/// is not the size it draws.
///
/// A DXF dimension carries two independent numbers - the distance between its
/// definition points (13/14, and 23/24 for the y of each) and the text it
/// prints (group 1, `<>` meaning "print what you measure"). A drawing built at
/// 1:50 and left at `$DIMLFAC = 1` measures 4.00 where the member is 200 mm; if
/// the text was typed in to say 200, the sheet reads right and lies to anyone
/// who measures it, draws a new dimension on it, or regenerates it.
///
/// So every dimension is checked twice:
///   * a dimension that prints its own measurement (`<>`) must measure what it
///     says, once `$DIMLFAC` is applied;
///   * a dimension with typed text must have that text equal to the same
///     arithmetic, or the sheet is carrying two numbers where it claims one.
///
/// The test reads the file as text, because that is what a draughtsman opens.
library;

/// One DIMENSION as it was written.
class DxfDimensionRead {
  DxfDimensionRead({
    required this.text,
    required this.measuredMm,
    required this.textPoint,
  });

  /// Group 1: `<>` when the dimension prints its own measurement.
  final String text;

  /// The distance between the definition points, in the file's own units.
  final double measuredMm;

  /// Group 11/21, where the number is printed.
  final (double, double) textPoint;

  /// The number the text carries, or null when the text is not a number.
  double? get printed {
    final digits = StringBuffer();
    for (final ch in text.split('')) {
      if (ch == '-' || ch == '.' || (ch.codeUnitAt(0) >= 48 && ch.codeUnitAt(0) <= 57)) {
        digits.write(ch);
      }
    }
    return double.tryParse(digits.toString());
  }
}

/// Every DIMENSION in a DXF, and the header values the check needs.
class DxfRead {
  DxfRead._(this.dimensions, this.dimlfac, this.dimscale);

  final List<DxfDimensionRead> dimensions;
  final double dimlfac;
  final double dimscale;

  static DxfRead parse(String dxf) {
    final lines = dxf.split('\n').map((l) => l.trim()).toList();
    // Group codes are right-aligned and the value is the next line; pairs are
    // read from the raw text so nothing about the entity model is assumed.
    final pairs = <(int, String)>[];
    for (var i = 0; i + 1 < lines.length; i += 2) {
      final code = int.tryParse(lines[i]);
      if (code == null) continue;
      pairs.add((code, lines[i + 1]));
    }

    var dimlfac = 1.0, dimscale = 1.0;
    for (var i = 0; i + 1 < pairs.length; i++) {
      final value = pairs[i].$2;
      if (value == r'$DIMLFAC' && pairs[i + 1].$1 == 40) {
        dimlfac = double.tryParse(pairs[i + 1].$2) ?? 1.0;
      } else if (value == r'$DIMSCALE' && pairs[i + 1].$1 == 40) {
        dimscale = double.tryParse(pairs[i + 1].$2) ?? 1.0;
      }
    }

    final dims = <DxfDimensionRead>[];
    Map<int, String>? current;
    String? type;

    void flush() {
      if (type == 'DIMENSION' && current != null) {
        final d = current!;
        double v(int code) => double.tryParse(d[code] ?? '') ?? 0;
        final dx = v(14) - v(13);
        final dy = v(24) - v(23);
        dims.add(DxfDimensionRead(
          text: d[1] ?? '<>',
          measuredMm: math.sqrt(dx * dx + dy * dy),
          textPoint: (v(11), v(21)),
        ));
      }
      current = null;
      type = null;
    }

    for (final (code, value) in pairs) {
      if (code == 0) {
        flush();
        type = value;
        current = <int, String>{};
        continue;
      }
      current?[code] = value;
    }
    flush();
    return DxfRead._(dims, dimlfac, dimscale);
  }
}

/// The guard itself, run against any DXF this app writes.
void expectDimensionsTellTheTruth(String dxf, {required String sheet}) {
  final read = DxfRead.parse(dxf);
  expect(read.dimensions, isNotEmpty,
      reason: '$sheet: a sheet with no dimension cannot be built from');

  for (var i = 0; i < read.dimensions.length; i++) {
    final d = read.dimensions[i];
    final drawn = d.measuredMm * read.dimlfac;
    final at = d.textPoint;
    if (d.text == '<>') {
      // Prints its own measurement: the number on the sheet is `drawn`. It is
      // only the member's size when the file says so, which is what dimlfac is
      // for. A 1:1 model space with dimlfac 1 is the honest case.
      expect(drawn, greaterThan(0),
          reason: '$sheet: dimension $i measures nothing at ${at.$1}, ${at.$2}');
      continue;
    }
    final printed = d.printed;
    expect(printed, isNotNull,
        reason: '$sheet: dimension $i prints "${d.text}", which is not a number');
    // The tolerance is a tenth of a millimetre: the file writes the text with
    // no decimals and the geometry is exact.
    expect((printed! - drawn).abs(), lessThan(0.1),
        reason: '$sheet: dimension $i prints ${d.text} but measures '
            '${drawn.toStringAsFixed(3)} (raw ${d.measuredMm.toStringAsFixed(3)} '
            'x dimlfac ${read.dimlfac}). The sheet carries two numbers where it '
            'claims one.');
  }
}

void main() {
  test('the guard catches a typed number over a scaled measurement', () {
    // The shape of the stair sheet as it was found: 1:50 geometry, the member's
    // size typed over it, dimlfac left at 1.
    const lying = '''
0
SECTION
2
ENTITIES
0
DIMENSION
1
200
13
0.0
23
0.0
14
4.0
24
0.0
0
ENDSEC
0
EOF
''';
    expect(() => expectDimensionsTellTheTruth(lying, sheet: 'lying'),
        throwsA(isA<TestFailure>()));
  });

  test('the guard passes a dimension that measures what it prints', () {
    const honest = '''
0
SECTION
2
ENTITIES
0
DIMENSION
1
<>
13
0.0
23
0.0
14
200.0
24
0.0
0
ENDSEC
0
EOF
''';
    expectDimensionsTellTheTruth(honest, sheet: 'honest');
  });
}
