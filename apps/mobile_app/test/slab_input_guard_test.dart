// A panel the engine cannot design is not a panel that passed.
//
// Four inputs used to fall through into the arithmetic and come out as a PASS:
//
//   * a span of zero gave an infinite ratio, which is not less than 2, so the
//     panel took the ONE-WAY path with M = wu x 0 and Q = 0 - two zeros that
//     every verdict compares favourably;
//   * a negative effective depth squared into a positive Mu,lim, because the
//     resistance is linear in d and the code's bracket is not;
//   * a continuity of 3 was clamped to 2 and designed as continuous at both
//     ends, which is a different moment and a thinner slab;
//   * rho_s returned a number at f_y <= 280 in one path and null - REVIEW - in
//     the other, for the same grade.
//
// The last one is the one that was only a contradiction: 0.6/f_y is the first
// term of the same MAX, so the value is the same either way and the two paths
// now read it from one place.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/slab_engine.dart';

PanelResult panel({
  double spanM = 5,
  double otherSpanM = 11,
  double wu = 12,
  double fcu = 30,
  double fy = 400,
  double thickness = 140,
  double cover = 20,
  double barDiameter = 10,
  int continuity = 1,
}) => designOneWayPanel(
  spanM: spanM,
  otherSpanM: otherSpanM,
  wu: wu,
  fcu: fcu,
  fy: fy,
  thickness: thickness,
  cover: cover,
  barDiameter: barDiameter,
  continuity: continuity,
);

void main() {
  group('a span that is not a length is INVALID, not a pass', () {
    test('a zero span', () {
      final r = panel(spanM: 0);
      expect(r.invalid, isTrue);
      expect(r.applicable, isFalse);
      expect(r.note, contains('INVALID'));
      expect(r.note, contains('span'));
      // The two verdicts that used to pass on zeros.
      expect(r.flexureOk, isFalse);
      expect(r.shearOk, isFalse);
      expect(r.thicknessOk, isFalse);
    });

    test('a negative span', () {
      final r = panel(spanM: -3);
      expect(r.invalid, isTrue);
      expect(r.flexureOk, isFalse);
    });

    test('the other span at zero: there is no two-way ratio to take', () {
      final r = panel(otherSpanM: 0);
      expect(r.invalid, isTrue);
      expect(r.note, contains('other span'));
    });

    test('a span that is not a number', () {
      final r = panel(spanM: double.nan);
      expect(r.invalid, isTrue);
    });
  });

  group('a section with no effective depth is INVALID', () {
    test('d = 0: a 60 mm slab on a 50 mm cover with a 20 mm bar', () {
      final r = panel(thickness: 60, cover: 50, barDiameter: 20);
      expect(r.invalid, isTrue);
      expect(r.note, contains('effective depth'));
      expect(r.flexureOk, isFalse);
    });

    test('d < 0: the slab is thinner than its own cover', () {
      final r = panel(thickness: 50, cover: 50, barDiameter: 20);
      expect(r.invalid, isTrue);
      expect(r.flexureOk, isFalse);
      expect(r.muLim, 0);
    });

    test('the screen input model refuses the same sections', () {
      expect(
        const SlabInputs(
          fcu: 30,
          fy: 400,
          cover: 50,
          barDiameter: 20,
          thickness: 60,
        ).isValid,
        isFalse,
      );
      expect(
        const SlabInputs(
          fcu: 30,
          fy: 400,
          cover: 20,
          barDiameter: 10,
          thickness: 140,
        ).isValid,
        isTrue,
      );
    });
  });

  group('a continuity code outside the table is INVALID', () {
    test('3 is not "both ends continuous"', () {
      final r = panel(continuity: 3);
      expect(r.invalid, isTrue);
      expect(r.note, contains('continuity'));
      // And it is not designed as the clamped 2 either.
      expect(r.mPos, 0);
      expect(r.mNeg, 0);
    });

    test('-1 is not "simply supported"', () {
      expect(panel(continuity: -1).invalid, isTrue);
    });

    test('the three codes the table has are all designed', () {
      for (final c in [0, 1, 2]) {
        final r = panel(continuity: c);
        expect(r.invalid, isFalse, reason: 'continuity $c');
        expect(r.applicable, isTrue, reason: 'continuity $c');
        expect(r.flexureOk, isTrue, reason: 'continuity $c');
      }
    });
  });

  test('a grade of zero is INVALID rather than divided through', () {
    expect(panel(fcu: 0).invalid, isTrue);
    expect(panel(fy: 0).invalid, isTrue);
  });

  group('rho_s is one number at f_y <= 280, in both paths', () {
    test('the design path and the screen read the same value', () {
      // 0.6 / 280 = 0.0021428..., and it is the first term of the MAX as well,
      // so the branch cannot move the minimum either way.
      expect(rhoSFor(280, 30), closeTo(0.6 / 280, 1e-12));
      const i = SlabInputs(
        fcu: 30,
        fy: 280,
        cover: 20,
        barDiameter: 10,
        thickness: 140,
      );
      expect(i.rhoS, closeTo(rhoSFor(280, 30), 1e-12));
      expect(i.asMinPerMetreMm2, closeTo(0.6 * 1000 * 140 / 280, 1e-9));
    });

    test('and the panel is designed on the same floor', () {
      final r = panel(fy: 280);
      expect(r.asMinPerMetreMm2, closeTo(0.6 * 1000 * 140 / 280, 1e-9));
      expect(r.invalid, isFalse);
    });

    test('above 280 the branch is unchanged', () {
      expect(rhoSFor(400, 35), closeTo(0.00165, 1e-12));
      const i = SlabInputs(
        fcu: 35,
        fy: 400,
        cover: 20,
        barDiameter: 10,
        thickness: 140,
      );
      expect(i.rhoS, closeTo(rhoSFor(400, 35), 1e-12));
    });
  });
}
