// The regression guard: the engines that were here before this directory are
// untouched, and where the new section engine overlaps them it agrees with them
// number for number.
//
// Nothing in lib/engine/section/ is imported by any existing engine, and this
// file is the evidence: it reads the old T and L functions from
// design/beam/section_properties.dart and asserts both that their answers are
// what they have always been and that the new engine reproduces them.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/section_properties.dart' as beam;
import 'package:astruct/engine/section/properties.dart';
import 'package:astruct/engine/section/shapes.dart';

void main() {
  group('the beam section properties, unchanged', () {
    // The reference tab's example: flange 1200 x 250 on a 300 web, overall
    // depth 700. A 435 000 mm2, 233.62 mm below the flange face, I 1.52456e10,
    // 1.778 times the web rectangle. These are the numbers the beam deflection
    // chain has been built on; a change here is a change to a design result.
    final t = beam.tSectionProperties(
      const beam.TSection(
        flangeWidthMm: 1200,
        flangeThicknessMm: 250,
        overallDepthMm: 700,
        webWidthMm: 300,
      ),
    );

    test('the T still gives its own numbers', () {
      expect(t.areaMm2, closeTo(435000, 1e-6));
      expect(t.centroidFromTopMm, closeTo(233.6207, 1e-4));
      expect(t.inertiaAboutXMm4, closeTo(1.52456e10, 1e6));
      expect(t.rectangleInertiaMm4, closeTo(8.575e9, 1e5));
      expect(t.ratioToRectangle, closeTo(1.778, 1e-3));
    });

    test('and the new engine agrees with it', () {
      final p = SectionProperties.of(
        const TSection(
          flangeWidthMm: 1200,
          flangeThicknessMm: 250,
          overallDepthMm: 700,
          webWidthMm: 300,
        ),
      );
      expect(p.areaMm2, closeTo(t.areaMm2, t.areaMm2 * 1e-12));
      expect(p.ixMm4, closeTo(t.inertiaAboutXMm4, t.inertiaAboutXMm4 * 1e-12));
      // The old function measures down from the flange face; the new one
      // measures up from the bottom. On a 700 deep section the two have to add
      // to 700.
      expect(p.cyMm, closeTo(700 - t.centroidFromTopMm, 1e-9));
    });

    test('the L still gives its own numbers, and the new engine matches', () {
      final l = beam.lSectionProperties(
        const beam.LSection(
          verticalDepthMm: 600,
          horizontalWidthMm: 400,
          verticalThicknessMm: 200,
          horizontalThicknessMm: 200,
        ),
      );
      expect(l.areaMm2, closeTo(160000, 1e-6));
      expect(l.centroidFromTopMm, closeTo(250, 1e-6));
      expect(l.centroidFromLeftMm, closeTo(150, 1e-6));

      final p = SectionProperties.of(
        const LSection(
          verticalDepthMm: 600,
          horizontalWidthMm: 400,
          verticalThicknessMm: 200,
          horizontalThicknessMm: 200,
        ),
      );
      expect(p.areaMm2, closeTo(l.areaMm2, 1e-6));
      expect(p.cxMm, closeTo(l.centroidFromLeftMm, 1e-9));
      expect(p.cyMm, closeTo(600 - l.centroidFromTopMm, 1e-9));
      expect(p.ixMm4, closeTo(l.inertiaAboutXMm4, l.inertiaAboutXMm4 * 1e-12));
      expect(p.iyMm4, closeTo(l.inertiaAboutYMm4, l.inertiaAboutYMm4 * 1e-12));
    });
  });
}
