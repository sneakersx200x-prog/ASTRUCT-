// engine: section_properties
// verification: level 2 (closed form), read from a data file
// source: test/engine/section/cases.json — the reference cases of the section
//         specification §6, each with its own source line
// units: mm, mm2, mm3, mm4, degrees  (no conversion inside the engine)
// tolerance: per case, from the file: 1e-6 relative, because the expected
//            numbers are printed to six decimals
// does NOT prove: that a design using these numbers is right. A section is not
//                 a member.
// reviewer: the numbers were re-derived by hand before they were written into
//           the file; the derivation of each is in the comment above its test
//           in section_reference_cases_test.dart
//
// The point of reading the numbers from a file rather than typing them in the
// test is the one §4 of the verification pattern makes: a number copied out of
// the engine's own output makes the test a mirror, and a mirror agrees with
// whatever it is shown.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/section/section_engine.dart';

/// The shape a case describes, built from its own kind and parameters.
SectionShape shapeOf(Map<String, dynamic> c) {
  final p = c['params'] as Map<String, dynamic>;
  double d(String key) => (p[key] as num).toDouble();
  switch (c['kind'] as String) {
    case 'rect':
      return RectangleSection(
        widthMm: d('widthMm'),
        depthMm: d('depthMm'),
        leftMm: d('leftMm'),
        bottomMm: d('bottomMm'),
      );
    case 'circle':
      return CircleSection(diameterMm: d('diameterMm'));
    case 'hollowCircle':
      return HollowCircleSection(
        outerDiameterMm: d('outerDiameterMm'),
        innerDiameterMm: d('innerDiameterMm'),
      );
    case 'rectWithHole':
      return rectangleWithHole(
        outer: RectangleSection(
          widthMm: d('widthMm'),
          depthMm: d('depthMm'),
          leftMm: d('leftMm'),
          bottomMm: d('bottomMm'),
        ),
        hole: RectangleSection(
          widthMm: d('holeWidthMm'),
          depthMm: d('holeDepthMm'),
          leftMm: d('holeLeftMm'),
          bottomMm: d('holeBottomMm'),
        ),
      );
    case 't':
      return TSection(
        flangeWidthMm: d('flangeWidthMm'),
        flangeThicknessMm: d('flangeThicknessMm'),
        overallDepthMm: d('overallDepthMm'),
        webWidthMm: d('webWidthMm'),
      );
    case 'l':
      return LSection(
        verticalDepthMm: d('verticalDepthMm'),
        horizontalWidthMm: d('horizontalWidthMm'),
        verticalThicknessMm: d('verticalThicknessMm'),
        horizontalThicknessMm: d('horizontalThicknessMm'),
        horizontalLegAtBottom: p['horizontalLegAtBottom'] as bool? ?? false,
      );
    case 'i':
      return ISection(
        overallDepthMm: d('overallDepthMm'),
        flangeWidthMm: d('flangeWidthMm'),
        flangeThicknessMm: d('flangeThicknessMm'),
        webThicknessMm: d('webThicknessMm'),
      );
    case 'channel':
      return ChannelSection(
        overallDepthMm: d('overallDepthMm'),
        flangeWidthMm: d('flangeWidthMm'),
        flangeThicknessMm: d('flangeThicknessMm'),
        webThicknessMm: d('webThicknessMm'),
      );
    case 'polygon':
      final points = (p['points'] as List<dynamic>)
          .map(
            (row) => Point2(
              ((row as List<dynamic>)[0] as num).toDouble(),
              (row[1] as num).toDouble(),
            ),
          )
          .toList(growable: false);
      final degrees = (p['rotateDeg'] as num?)?.toDouble();
      final section = PolygonSection(points, label: c['id'] as String);
      if (degrees == null) return section;
      return section.rotated(degrees * math.pi / 180);
    default:
      throw ArgumentError('unknown shape kind ${c['kind']}');
  }
}

void main() {
  final file = File('test/engine/section/cases.json');
  final data = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  final cases = (data['cases'] as List<dynamic>).cast<Map<String, dynamic>>();

  test('the case file is where the pattern says and holds at least three cases',
      () {
    expect(file.existsSync(), isTrue);
    expect(cases.length, greaterThanOrEqualTo(3));
    for (final c in cases) {
      expect(c['source'], isNotNull, reason: '${c['id']} has no source');
      expect(c['doesNotProve'], isNotNull,
          reason: '${c['id']} does not say what it fails to prove');
      expect(c['tolerance'], isNotNull, reason: '${c['id']} has no tolerance');
    }
  });

  for (final c in cases) {
    final id = c['id'] as String;
    test('$id — every field in the file', () {
      final p = SectionProperties.of(shapeOf(c));
      final expected = c['expected'] as Map<String, dynamic>;
      final tolerance = (c['tolerance'] as num).toDouble();
      final actual = <String, double?>{
        'areaMm2': p.areaMm2,
        'cxMm': p.cxMm,
        'cyMm': p.cyMm,
        'ixMm4': p.ixMm4,
        'iyMm4': p.iyMm4,
        'ixyMm4': p.ixyMm4,
        'sxTopMm3': p.sxTopMm3,
        'sxBottomMm3': p.sxBottomMm3,
        'sxLeftMm3': p.syLeftMm3,
        'sxRightMm3': p.syRightMm3,
        'zxMm3': p.zxMm3,
        'yPnaMm': p.yPnaMm,
      };
      for (final entry in expected.entries) {
        final want = (entry.value as num).toDouble();
        final got = actual[entry.key];
        printOnFailure('$id ${entry.key}: actual=$got expected=$want '
            'diff=${got == null ? 'null' : got - want}');
        expect(got, isNotNull, reason: '$id has no ${entry.key}');
        expect(
          got,
          want == 0 ? closeTo(0, 1e-6) : closeTo(want, want.abs() * tolerance),
          reason: '$id ${entry.key}',
        );
      }
    });
  }
}
