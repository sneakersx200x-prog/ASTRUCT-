// E_s and E_c, each with one source, and the chain that turns them into a width.
//
// E_s is figure (4-1) on printed 4-1 (PDF 82), read there as 200 kN/mm2. E_c is
// Eq [2-1] on printed 2-23 (PDF 51), 4400 sqrt(f_cu). Both numbers move every
// member's crack width, so each has exactly one copy in the tree, and the scan
// below is what keeps it at one: a second copy of either fails here.
//
// The arithmetic is checked against itself as well as against a number: the
// neutral axis is asserted to solve b x^2 / 2 = n A_s (d - x), which is the
// equation the code does not print, and the width is asserted to a value
// computed from that axis by hand.
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/tools/concrete_modulus.dart';
import 'package:astruct/engine/input/tools/crack_width.dart';
import 'package:astruct/engine/input/tools/steel_modulus.dart';

void main() {
  test('E_s is the figure on printed 4-1, and the line says so', () {
    expect(kEsMpa, 200000);
    expect(kEsSourceLine, contains('fig (4-1)'));
    expect(kEsSourceLine, contains('p.4-1'));
    expect(kEsSourceLine, contains('PDF 82'));
  });

  test('one copy of E_s and one copy of E_c in the tree', () {
    // A comment may quote a number it is explaining; the code may not carry a
    // second copy of it. The scan reads the line up to its comment marker.
    final esOffenders = <String>[];
    final ecOffenders = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      for (final line in f.readAsStringSync().split('\n')) {
        final code = line.split('//').first;
        if (code.contains('200000') &&
            !f.path.endsWith('steel_modulus.dart')) {
          esOffenders.add('${f.path}: $line');
        }
        if (code.contains('4400') && !f.path.endsWith('concrete_modulus.dart')) {
          ecOffenders.add('${f.path}: $line');
        }
      }
    }
    expect(
      esOffenders,
      isEmpty,
      reason: 'E_s has one source, steel_modulus.dart; these compute another',
    );
    expect(
      ecOffenders,
      isEmpty,
      reason: 'E_c has one source, concrete_modulus.dart; these compute another',
    );
  });

  test('the neutral axis solves b x^2 / 2 = n A_s (d - x)', () {
    const b = 250.0, d = 467.0, n = 8.3;
    final as = 3 * math.pi * 16 * 16 / 4;
    final x = neutralAxisMm(bMm: b, dMm: d, asMm2: as, n: n);
    // The equation itself, to the last bit the double can hold.
    expect(b * x * x / 2, closeTo(n * as * (d - x), 1e-6));
    // And the same axis as the closed-form ratio k, so the two cannot drift.
    final rho = as / (b * d);
    final k = math.sqrt(2 * rho * n + (rho * n) * (rho * n)) - rho * n;
    expect(x, closeTo(k * d, 1e-9));
  });

  test('a cracked section: n, x, z, f_s, and the width they produce', () {
    // 250 x 500, 3T16, C30/fy400, cover 25, exposure section 2, M 60 kN.m.
    // n = 200000 / 24099.79 = 8.2988, x = 118.19 mm, z = 427.60 mm,
    // f_s = 232.63 N/mm2, s_rm = 104.71 mm, eps_sm = 8.6023e-4, w_k = 0.1531.
    final r = crackCheckForRectangularSection(
      section: ExposureSection.second,
      bMm: 250,
      hMm: 500,
      coverMm: 25,
      barDiaMm: 16,
      barCount: 3,
      fcu: 30,
      fy: 400,
      serviceMomentKnm: 60,
      ecMpa: ecMpaFromCode(fcu: 30),
    );
    expect(r.wkMm, closeTo(0.1531, 0.0001));
    expect(r.wMaxMm, 0.20); // table 4-12, second section
    expect(r.sRmMm, closeTo(104.71, 0.01));
    expect(r.epsSm, closeTo(8.6023e-4, 1e-8));
    expect(r.passes, isTrue);
    expect(crackLine(r), contains('E_s = 200000 N/mm2'));
  });

  test('a section below its cracking moment reports no crack, not 0.000 mm', () {
    // The stair flight: 1000 wide, 150 thick, 5 phi 12 per metre, M 7.3 kN.m.
    // M_cr is 12.32 kN.m, so the service moment never cracks it.
    final r = crackCheckForRectangularSection(
      section: ExposureSection.second,
      bMm: 1000,
      hMm: 150,
      coverMm: 20,
      barDiaMm: 12,
      barCount: 5,
      fcu: 30,
      fy: 400,
      serviceMomentKnm: 7.3,
      ecMpa: ecMpaFromCode(fcu: 30),
    );
    expect(r.uncracked, isTrue);
    expect(r.wkMm, 0);
    expect(crackLine(r), contains('no crack'));
    expect(crackLine(r), isNot(contains('0.000 mm')));
  });
}
