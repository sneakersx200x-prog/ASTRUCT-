// The beam's crack width: the numbers, and the states it refuses in.
//
// The arithmetic is crack_width.dart's, checked in its own test; what this file
// holds is the beam's own call - the section it uses, the modulus it uses, and
// the four refusals, each of which must name what is missing rather than fall
// back to the lighter reading.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/beam_crack.dart';
import 'package:astruct/engine/input/tools/crack_width.dart';

/// A 250 x 500 beam, 3T16, C30/fy400, cover 25, second exposure section.
BeamCrackResult _beam({
  double b = 250,
  double h = 500,
  double cover = 25,
  double bar = 16,
  int count = 3,
  double? fcu = 30,
  double? fy = 400,
  double? moment = 60,
  ExposureSection? section = ExposureSection.second,
  double? ec,
  bool sustained = false,
}) => beamCrack(
  bMm: b,
  hMm: h,
  coverMm: cover,
  barDiaMm: bar,
  barCount: count,
  fcu: fcu,
  fy: fy,
  serviceMomentKnm: moment,
  section: section,
  ecMpa: ec,
  sustainedLoad: sustained,
);

void main() {
  group('computed', () {
    test('a 60 kNm service moment cracks a 250x500 beam and the width prints', () {
      final r = _beam();
      expect(r.computed, isTrue);
      expect(r.refusal, isNull);
      final w = r.width!;
      expect(w.wkMm, greaterThan(0));
      expect(w.wMaxMm, 0.20); // second section, Table 4-12
      expect(w.uncracked, isFalse);
      expect(r.line(), contains('crack width'));
      expect(r.line(), contains('0.20 mm'));
      expect(r.line(), isNot(contains('no crack')));
    });

    test('the cracking moment is f_ctr I_g / y_t, and 60 kNm is above it', () {
      // 0.6 sqrt(30) = 3.286 N/mm2, I_g = 250*500^3/12, y_t = 250.
      const fctr = 0.6 * 5.477225575051661;
      const ig = 250 * 500 * 500 * 500 / 12;
      final mcr = fctr * ig / 250 / 1e6;
      expect(mcr, closeTo(34.23, 0.01));
      // A moment under it leaves the section uncracked; one over it does not.
      expect(_beam(moment: 20).width!.uncracked, isTrue);
      expect(_beam(moment: 60).width!.uncracked, isFalse);
    });

    test('the modulus is the code 4400 sqrt(fcu) and the result says so', () {
      final r = _beam();
      expect(r.ecSource, BeamCrackEcSource.code);
      expect(r.ecMpa!, closeTo(4400 * 5.477225575051661, 1e-6));
      expect(r.ecMpa!, closeTo(24099.79, 0.01));
    });

    test('a supplied modulus is used and named as the caller\'s', () {
      final r = _beam(ec: 30000);
      expect(r.ecSource, BeamCrackEcSource.supplied);
      expect(r.ecMpa, 30000);
      // A stiffer concrete carries the same moment on a shallower neutral axis:
      // the steel stress, and so the width, is not the same number.
      expect(r.width!.wkMm, isNot(closeTo(_beam().width!.wkMm, 1e-9)));
    });

    test('a sustained load uses beta2 = 0.50, and the width grows', () {
      // beta2 halves the deduction of [4-85], so the same steel strain gives a
      // wider crack: sustained loading is the worse case, not the lighter one.
      final short = _beam();
      final sustained = _beam(sustained: true);
      expect(sustained.width!.epsSm, greaterThan(short.width!.epsSm));
      expect(sustained.width!.wkMm, greaterThan(short.width!.wkMm));
    });
  });

  group('refused, with the reason', () {
    test('no section', () {
      final r = _beam(h: 0);
      expect(r.computed, isFalse);
      expect(r.refusal, BeamCrackRefusal.section);
      expect(r.line(), contains('not set'));
      expect(r.width, isNull);
    });

    test('no grades', () {
      expect(_beam(fcu: null).refusal, BeamCrackRefusal.grades);
      expect(_beam(fy: 0).refusal, BeamCrackRefusal.grades);
    });

    test('no exposure section: it is never assumed to be the lightest', () {
      final r = _beam(section: null);
      expect(r.refusal, BeamCrackRefusal.exposure);
      expect(r.line(), contains('Table 4-11'));
      // The refusal happens before any width exists.
      expect(r.width, isNull);
    });

    test('no service moment, and a zero moment is the same state', () {
      expect(_beam(moment: null).refusal, BeamCrackRefusal.moment);
      final zero = _beam(moment: 0);
      expect(zero.refusal, BeamCrackRefusal.moment);
      expect(zero.width, isNull);
      // A zero moment would otherwise print a 0.000 mm width against 0.20 mm,
      // which reads as a member that passed.
      expect(zero.line(), isNot(contains('0.000')));
    });
  });

  group('the shared line', () {
    test('an uncracked section says so instead of printing 0.000 mm', () {
      final r = _beam(moment: 20);
      expect(r.width!.uncracked, isTrue);
      expect(r.line(), contains('no crack'));
      expect(r.line(), isNot(contains('0.000 mm')));
      expect(r.line(), contains('M_cr/M'));
    });
  });
}
