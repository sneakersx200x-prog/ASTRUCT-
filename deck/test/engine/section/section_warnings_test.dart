// engine: section_properties
// verification: level 1 (identity) and the contract of §7
// source: the section specification §7 — every refusal and every warning, one
//         case each
// units: mm, mm2
// tolerance: exact kinds; no numeric tolerance is needed to assert which
//            exception was thrown
// does NOT prove: that a case the engine accepts is a shape anyone would build
// reviewer: the five warnings of §7 were pinned one by one, so removing any of
//           them, or letting a new warning shadow one, fails here
//
// A refusal is a test, not a reading of the code: "it throws somewhere" is not
// evidence that it throws for the reason the specification gives.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/section/section_engine.dart';

/// The kind of a refusal, or null when nothing was thrown.
SectionGeometryError? refusalOf(void Function() body) {
  try {
    body();
    return null;
  } on SectionGeometryException catch (e) {
    return e.error;
  }
}

void main() {
  group('§7.6 the refusals, one case each', () {
    test('emptyPolygon', () {
      expect(refusalOf(() => propertiesOf(outer: const <Point2>[])),
          SectionGeometryError.emptyPolygon);
    });

    test('tooFewVertices', () {
      expect(
        refusalOf(
          () => propertiesOf(
            outer: const <Point2>[Point2(0, 0), Point2(100, 0)],
          ),
        ),
        SectionGeometryError.tooFewVertices,
      );
    });

    test('nonFiniteCoordinate', () {
      expect(
        refusalOf(
          () => propertiesOf(
            outer: const <Point2>[
              Point2(0, 0),
              Point2(double.nan, 0),
              Point2(0, 100),
            ],
          ),
        ),
        SectionGeometryError.nonFiniteCoordinate,
      );
    });

    test('overlappingHoles', () {
      expect(
        refusalOf(
          () => propertiesOf(
            outer: const <Point2>[
              Point2(0, 0),
              Point2(400, 0),
              Point2(400, 400),
              Point2(0, 400),
            ],
            holes: const <List<Point2>>[
              <Point2>[
                Point2(50, 50),
                Point2(200, 50),
                Point2(200, 200),
                Point2(50, 200),
              ],
              <Point2>[
                Point2(150, 150),
                Point2(300, 150),
                Point2(300, 300),
                Point2(150, 300),
              ],
            ],
          ),
        ),
        SectionGeometryError.overlappingHoles,
      );
    });

    test('selfIntersecting', () {
      expect(
        refusalOf(
          () => propertiesOf(
            outer: const <Point2>[
              Point2(0, 0),
              Point2(200, 200),
              Point2(200, 0),
              Point2(0, 200),
            ],
          ),
        ),
        SectionGeometryError.selfIntersecting,
      );
    });

    test('zeroArea', () {
      expect(
        refusalOf(
          () => propertiesOf(
            outer: const <Point2>[Point2(0, 0), Point2(100, 0), Point2(200, 0)],
          ),
        ),
        SectionGeometryError.zeroArea,
      );
    });

    test('duplicateVertex', () {
      expect(
        refusalOf(
          () => propertiesOf(
            outer: const <Point2>[
              Point2(0, 0),
              Point2(100, 0),
              Point2(100, 0),
              Point2(100, 100),
            ],
          ),
        ),
        SectionGeometryError.duplicateVertex,
      );
    });

    test('holeOutsideOuter', () {
      expect(
        refusalOf(
          () => propertiesOf(
            outer: const <Point2>[
              Point2(0, 0),
              Point2(100, 0),
              Point2(100, 100),
              Point2(0, 100),
            ],
            holes: const <List<Point2>>[
              <Point2>[
                Point2(80, 80),
                Point2(120, 80),
                Point2(120, 120),
                Point2(80, 120),
              ],
            ],
          ),
        ),
        SectionGeometryError.holeOutsideOuter,
      );
    });
  });

  group('§7 the five warnings, one case each', () {
    test('slenderNeck: a neck thinner than 0.01 mm', () {
      // An E with a 0.005 mm slot between its two arms: the edge at y = 40 and
      // the edge at y = 40.005 are 0.005 mm apart, which is under the 0.01 mm
      // the specification names.
      final p = propertiesOf(
        outer: const <Point2>[
          Point2(0, 0),
          Point2(100, 0),
          Point2(100, 40),
          Point2(10, 40),
          Point2(10, 40.005),
          Point2(100, 40.005),
          Point2(100, 80.005),
          Point2(0, 80.005),
        ],
        label: 'thin neck',
      );
      expect(p.warns(SectionWarningKind.slenderNeck), isTrue);
      final neck = p.warnings.firstWhere(
        (w) => w.kind == SectionWarningKind.slenderNeck,
      );
      expect(neck.value, closeTo(0.005, 1e-9));
      expect(p.defects, isNotEmpty);
    });

    test('principalAxesRotated: an L, whose axes are 45 degrees off', () {
      final p = propertiesOf(
        outer: const <Point2>[
          Point2(0, 0),
          Point2(400, 0),
          Point2(400, 100),
          Point2(100, 100),
          Point2(100, 400),
          Point2(0, 400),
        ],
      );
      expect(p.warns(SectionWarningKind.principalAxesRotated), isTrue);
      final warning = p.warnings.firstWhere(
        (w) => w.kind == SectionWarningKind.principalAxesRotated,
      );
      expect(warning.value, closeTo(45, 1e-6));
    });

    test('disconnectedSection: two boxes a metre apart', () {
      final p = SectionProperties.of(
        CompositeSection(
          parts: const <SectionPart>[
            SectionPart(
              shape: RectangleSection(widthMm: 100, depthMm: 100),
            ),
            SectionPart(
              shape: RectangleSection(
                widthMm: 100,
                depthMm: 100,
                leftMm: 1000,
              ),
            ),
          ],
        ),
      );
      expect(p.warns(SectionWarningKind.disconnectedSection), isTrue);
      expect(p.isConnected, isFalse);
      expect(p.zxMm3, isNull);
      expect(p.defects, isNotEmpty);
    });

    test('collinearVertex: a midpoint on an edge, dropped, area unchanged', () {
      final p = propertiesOf(
        outer: const <Point2>[
          Point2(0, 0),
          Point2(50, 0),
          Point2(100, 0),
          Point2(100, 100),
          Point2(0, 100),
        ],
      );
      expect(p.warns(SectionWarningKind.collinearVertex), isTrue);
      expect(p.areaMm2, closeTo(10000, 1e-6));
      // A note, not a defect: the section is fine, the outline had a spare
      // vertex.
      expect(p.defects, isEmpty);
      expect(p.notes, isNotEmpty);
    });

    test('windingReversed: clockwise vertices, reversed, same answer', () {
      final clockwise = propertiesOf(
        outer: const <Point2>[
          Point2(0, 0),
          Point2(0, 100),
          Point2(100, 100),
          Point2(100, 0),
        ],
      );
      expect(clockwise.warns(SectionWarningKind.windingReversed), isTrue);
      expect(clockwise.areaMm2, closeTo(10000, 1e-6));
      expect(clockwise.defects, isEmpty);
      expect(clockwise.notes, isNotEmpty);
    });

    test('a clean rectangle carries no warning at all', () {
      final p = propertiesOf(
        outer: const <Point2>[
          Point2(0, 0),
          Point2(300, 0),
          Point2(300, 500),
          Point2(0, 500),
        ],
      );
      expect(p.warnings, isEmpty);
      expect(p.defects, isEmpty);
      expect(p.notes, isEmpty);
    });
  });

  group('the split a screen needs', () {
    test('defects are about the section, notes are about the drawing', () {
      // An L drawn clockwise, with its axes off the drawn ones: one note and
      // one defect, in that order of severity.
      final p = propertiesOf(
        outer: const <Point2>[
          Point2(0, 0),
          Point2(0, 400),
          Point2(100, 400),
          Point2(100, 100),
          Point2(400, 100),
          Point2(400, 0),
        ],
      );
      expect(p.notes.map((w) => w.kind),
          contains(SectionWarningKind.windingReversed));
      expect(
        p.defects.map((w) => w.kind),
        contains(SectionWarningKind.principalAxesRotated),
      );
      // The same warning never appears in both lists.
      for (final w in p.notes) {
        expect(p.defects.contains(w), isFalse);
      }
    });
  });
}
