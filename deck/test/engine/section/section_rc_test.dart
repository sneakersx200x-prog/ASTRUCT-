// The reinforced-concrete section: gross, transformed, cracked, and the stress
// a service moment puts on it.
//
// The cracked numbers are checked against the algebra a textbook prints for a
// rectangular section, and the same general solver is then used on a T whose
// neutral axis lands in the flange, where the algebra is written out by hand
// above the test.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/section/rc_section.dart';
import 'package:astruct/engine/section/shapes.dart';

/// A 300 x 600 rectangle with 1500 mm2 at d = 550, on n = 10.
ReinforcedSection textbook() => rectangularReinforced(
      widthMm: 300,
      overallDepthMm: 600,
      asMm2: 1500,
      effectiveDepthMm: 550,
      esMpa: 200000,
      ecMpa: 20000,
    );

void main() {
  group('the textbook rectangle, cracked', () {
    // b = 300, d = 550, As = 1500, n = Es / Ec = 10.
    //
    //   b x^2 / 2 + n As x - n As d = 0
    //   150 x^2 + 15000 x - 8 250 000 = 0
    //   x = (-15000 + sqrt(15000^2 + 4*150*8 250 000)) / 300
    //     = (-15000 + sqrt(5 175 000 000)) / 300 = 189.79158 mm
    //
    //   Icr = b x^3 / 3 + n As (d - x)^2
    //       = 100 * 189.79158^3 + 15000 * 360.20842^2
    //       = 6.8365e8 + 1.9463e9 = 2.6298969e9 mm4
    //
    //   the steel's own share is n As (d - x)^2 = 1.9462516e9 mm4
    //   the gross second moment is 300 * 600^3 / 12 = 5.4e9 mm4
    test('the neutral axis and Icr are the quadratic root', () {
      final cracked = textbook().cracked();
      expect(cracked.naDepthMm, closeTo(189.79157616563597, 1e-6));
      expect(cracked.icrMm4, closeTo(2629896874.0951858, 1e-3));
      expect(cracked.steelOnlyMm4, closeTo(1946251629.018552, 1e-3));
      expect(
        cracked.compressionAreaMm2,
        closeTo(300 * 189.79157616563597, 1e-6),
      );
    });

    test('the general solver is the closed form, not a second rule', () {
      // The same numbers from the closed-form functions the file exports, so a
      // change to either has to face the other.
      final byAlgebra = crackedNeutralAxisRectangleMm(
        widthMm: 300,
        effectiveDepthMm: 550,
        asMm2: 1500,
        modularRatio: 10,
      );
      final inertiaByAlgebra = crackedInertiaRectangleMm4(
        widthMm: 300,
        effectiveDepthMm: 550,
        asMm2: 1500,
        modularRatio: 10,
      );
      expect(byAlgebra, closeTo(189.79157616563597, 1e-9));
      expect(inertiaByAlgebra, closeTo(2629896874.0951858, 1e-6));
      final cracked = textbook().cracked();
      expect(cracked.naDepthMm, closeTo(byAlgebra, 1e-6));
      expect(cracked.icrMm4, closeTo(inertiaByAlgebra, 1e-3));
    });

    test('Icr sits between the steel alone and the gross section', () {
      final cracked = textbook().cracked();
      final section = textbook();
      // The upper bound has to be the gross second moment about the SAME axis:
      // a second moment about the centroid is the smallest the area has, so
      // comparing Icr about the neutral axis with Ig about the centroid would be
      // comparing two different lines.
      final yNa = section.yOfDepth(cracked.naDepthMm);
      final grossAboutNa =
          section.concrete.moments.about(0, yNa).secondAboutXMm4;
      expect(cracked.steelOnlyMm4, lessThan(cracked.icrMm4));
      expect(cracked.icrMm4, lessThan(grossAboutNa));
      // The centroidal figure is the smallest second moment the area has, so
      // the gross moment about the neutral axis is the larger of the two by
      // A (x - y_c)^2. For this section that term is 2.19e9 mm4, which is why
      // comparing Icr with the printed Ig would be the wrong comparison.
      expect(grossAboutNa, greaterThan(section.gross.ixMm4));
    });
  });

  group('the uncracked transformed section', () {
    test(
      '(n - 1) times the steel, because the concrete is already counted',
      () {
        // A = 300*600 + 9*1500 = 193 500 mm2
        // cy = (180 000*300 + 13 500*550) / 193 500 = 317.44186 mm
        // It = 5.4e9 + 180 000*(317.44186 - 300)^2 + 13 500*(550 - 317.44186)^2
        //    = 5.4e9 + 5.4759e7 + 7.3012e8 = 6.1848837e9 mm4
        // In the geometry's own coordinates (y up from the bottom) the centroid
        // is 282.55814 mm; measured down from the top, as the arithmetic above
        // was done, that is 600 - 282.55814 = 317.44186 mm.
        final t = textbook().uncrackedTransformed;
        expect(t.areaMm2, closeTo(193500, 1e-6));
        expect(t.cyMm, closeTo(282.5581395348837, 1e-9));
        expect(t.ixMm4, closeTo(6184883720.930233, 1e-2));
        // The centroid moves down, towards the steel - from 300 mm above the
        // bottom to 282.56 - which is the whole effect of counting steel as
        // concrete of a different stiffness.
        expect(t.cyMm, lessThan(textbook().gross.cyMm));
      },
    );
  });

  group('the stress under a service moment', () {
    test('100 kN m on the textbook section', () {
      // sigma_c = M x / Icr = 1e8 * 189.79158 / 2.6298969e9 = 7.2167 MPa
      // sigma_s = n M (d - x) / Icr = 10 * 1e8 * 360.20842 / 2.6298969e9
      //         = 136.97 MPa
      final s = textbook().stressUnder(100);
      expect(s.concreteCompressionMpa, closeTo(7.216692716551239, 1e-6));
      expect(s.steelTensionMpa, closeTo(136.96674853773249, 1e-6));
      expect(s.steelCompressionMpa, closeTo(0, 1e-9));
    });

    test('the stress is linear in the moment', () {
      final a = textbook().stressUnder(100);
      final b = textbook().stressUnder(200);
      expect(
        b.concreteCompressionMpa,
        closeTo(2 * a.concreteCompressionMpa, 1e-9),
      );
      expect(b.steelTensionMpa, closeTo(2 * a.steelTensionMpa, 1e-9));
    });
  });

  group('a T whose neutral axis lands in the flange', () {
    // Flange 1200 x 250 at the top on a 300 web, 700 deep. As = 6000 at
    // d = 650, n = 10.
    //
    //   assume x < 250, so the compression zone is the full flange width:
    //   1200 x^2 / 2 + 60 000 (x - 650) = 0
    //   600 x^2 + 60 000 x - 39 000 000 = 0
    //   x = (-100 + sqrt(10 000 + 260 000)) / 2 = 209.80762 mm  (< 250, so the
    //   assumption holds)
    //   Icr = 1200 * 209.80762^3 / 3 + 60 000 * 440.19238^2
    //       = 3.6946e9 + 1.1626e10 = 1.5320388e10 mm4
    final t = ReinforcedSection(
      concrete: const TSection(
        flangeWidthMm: 1200,
        flangeThicknessMm: 250,
        overallDepthMm: 700,
        webWidthMm: 300,
      ),
      steel: const <SteelLayer>[
        SteelLayer(areaMm2: 6000, depthMm: 650, label: 'tension'),
      ],
      esMpa: 200000,
      ecMpa: 20000,
    );

    test('the neutral axis and Icr, hand-computed', () {
      final cracked = t.cracked();
      expect(cracked.naDepthMm, closeTo(209.80762113533157, 1e-5));
      expect(cracked.icrMm4, closeTo(15320388458.692093, 1e-1));
      expect(cracked.steelOnlyMm4, closeTo(11626159824.632147, 1e-1));
      expect(cracked.naDepthMm, lessThan(250));
    });

    test(
      'and it is still less stiff than the gross section about that line',
      () {
        final cracked = t.cracked();
        final grossAboutNa = t.concrete.moments
            .about(0, t.yOfDepth(cracked.naDepthMm))
            .secondAboutXMm4;
        expect(grossAboutNa, closeTo(15492469484.85693, 1e-1));
        expect(cracked.icrMm4, lessThan(grossAboutNa));
      },
    );
  });

  group('the arithmetic of the layers', () {
    test(
        'compression steel raises the neutral axis towards the compression face',
        () {
      final singly = textbook().cracked();
      final doubly = rectangularReinforced(
        widthMm: 300,
        overallDepthMm: 600,
        asMm2: 1500,
        effectiveDepthMm: 550,
        asDashMm2: 500,
        asDashDepthMm: 50,
        esMpa: 200000,
        ecMpa: 20000,
      ).cracked();
      expect(doubly.naDepthMm, lessThan(singly.naDepthMm));
      // and it is stiffer: a compression layer is counted at n As about a small
      // lever from the axis, which is worth more than the concrete it displaces.
      expect(doubly.icrMm4, greaterThan(singly.icrMm4));
    });

    test('the modular ratio is Es over Ec', () {
      expect(textbook().modularRatio, closeTo(10, 1e-12));
    });

    test('a layer outside the section is refused', () {
      expect(
        () => rectangularReinforced(
          widthMm: 300,
          overallDepthMm: 600,
          asMm2: 1500,
          effectiveDepthMm: 650,
          esMpa: 200000,
          ecMpa: 20000,
        ),
        throwsArgumentError,
      );
    });

    test('a modulus of zero is refused', () {
      expect(
        () => rectangularReinforced(
          widthMm: 300,
          overallDepthMm: 600,
          asMm2: 1500,
          effectiveDepthMm: 550,
          esMpa: 200000,
          ecMpa: 0,
        ),
        throwsArgumentError,
      );
    });
  });

  group('the conversion between the two languages', () {
    test('a depth from the top face is a y from the bottom', () {
      final s = textbook();
      expect(s.topYMm, closeTo(600, 1e-12));
      expect(s.yOfDepth(550), closeTo(50, 1e-12));
      expect(s.depthOfY(50), closeTo(550, 1e-12));
      // The neutral axis at 189.79 mm below the top is 410.21 mm above the
      // bottom, and the compression zone is the part of the shape above it.
      final cracked = s.cracked();
      final above = s.concrete.momentsAbove(s.yOfDepth(cracked.naDepthMm));
      expect(above.areaMm2, closeTo(300 * cracked.naDepthMm, 1e-6));
    });

    test('a circle and a pipe crack on the same rule, through the polygon', () {
      // No closed form is asserted here - a circle's cracked neutral axis is a
      // circular segment and the algebra is not a quadratic. What is asserted
      // is that the analysis runs, that the axis is inside the section, and
      // that the stiffness falls between the steel alone and the gross.
      final s = ReinforcedSection(
        concrete: const CircleSection(diameterMm: 600),
        steel: const <SteelLayer>[SteelLayer(areaMm2: 2000, depthMm: 520)],
        esMpa: 200000,
        ecMpa: 20000,
      );
      final cracked = s.cracked();
      expect(cracked.naDepthMm, greaterThan(0));
      expect(cracked.naDepthMm, lessThan(600));
      expect(cracked.icrMm4, greaterThan(cracked.steelOnlyMm4));
      final grossAboutNa = s.concrete.moments
          .about(0, s.yOfDepth(cracked.naDepthMm))
          .secondAboutXMm4;
      expect(cracked.icrMm4, lessThan(grossAboutNa));
      // The compression zone is a segment of the circle, so it is less than the
      // rectangle that would bound it.
      expect(cracked.compressionAreaMm2, lessThan(600 * cracked.naDepthMm));
      expect(cracked.compressionAreaMm2, greaterThan(0));
    });
  });
}
