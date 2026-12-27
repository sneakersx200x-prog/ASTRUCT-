// The slab cap on t_ef, p.4-70 (PDF 150): «A_cef = مساحة قطاع الخرسانة الفعال في
// الشد… وتساوي عرض القطاع مضروبا في العمق t_cef حيث t_cef تساوي مرتين ونصف
// المسافة من سطح الشد إلى مركز صلب تسليح الشد، وبحيث لا تزيد في البلاطات عن
// (t − c)/3».
//
// The cap is printed, so a slab checked without it is checked on a tension zone
// wider than the clause allows: A_cef comes out larger, rho_r smaller, s_rm
// larger and the crack wider. Applying it moves the width DOWN, which is the
// direction that needs saying out loud - a slab that failed on the uncapped
// width can pass on the capped one.
//
// The neutral axis depth c is the caller's: this unit does not analyse a
// section. A slab that comes in without it keeps 2.5 d' and says the cap was
// not applied, rather than having a c guessed for it.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/tools/crack_width.dart';

/// A 1000 x 140 slab, T10 at 167 (6 bars per metre), cover 25, C30/fy400,
/// service moment 12 kN.m against a cracking moment of 10.74 kN.m, exposure
/// section 2.
CrackWidthResult _slab({
  bool slab = true,
  double? c,
  int count = 6,
  double moment = 12,
}) => crackWidth(
  CrackWidthInput(
    section: ExposureSection.second,
    fcu: 30,
    fy: 400,
    bMm: 1000,
    hMm: 140,
    coverMm: 25,
    barDiaMm: 10,
    barCount: count,
    serviceMomentKnm: moment,
    igMm4: 1000 * 140 * 140 * 140 / 12,
    ytMm: 70,
    crackingMomentKnm: 0.6 * 5.477225575051661 * (1000 * 140 * 140 * 140 / 12) / 70 / 1e6,
    steelStressMpa: 200,
    slab: slab,
    slabNeutralAxisMm: c,
  ),
);

void main() {
  test('a beam keeps 2.5 d\' and says the clause prints no cap for it', () {
    final r = _slab(slab: false);
    // 2.5 x (25 + 10/2) = 75 mm, rho_r = 471.2 / 75000 = 0.006283,
    // s_rm = 50 + 0.1 x (10 / 0.006283) = 209.15 mm, w_k = 0.1279 mm.
    expect(r.sRmMm, closeTo(209.15, 0.05));
    expect(r.rhoR, closeTo(0.006283, 1e-6));
    expect(r.wkMm, closeTo(0.1279, 0.001));
    expect(r.notes.any((n) => n.contains('a beam, where p.4-70 prints no cap')),
        isTrue);
  });

  test('a slab without c is not capped, and says so', () {
    final r = _slab();
    expect(r.sRmMm, closeTo(209.15, 0.05));
    expect(r.notes.any((n) => n.contains('the slab cap (t - c)/3 of p.4-70 is '
        'NOT applied')), isTrue);
  });

  test('a slab with c takes the smaller of 2.5 d\' and (t - c)/3', () {
    // c = 30 mm: (140 - 30)/3 = 36.67 against 2.5 d' = 75, so the cap governs.
    // rho_r = 471.2 / 36666.7 = 0.012852, s_rm = 127.81 mm, w_k = 0.0782 mm.
    final r = _slab(c: 30);
    expect(r.rhoR, closeTo(0.012852, 1e-6));
    expect(r.sRmMm, closeTo(127.81, 0.05));
    expect(r.wkMm, closeTo(0.0782, 0.001));
    expect(r.notes.any((n) => n.contains('the slab cap of p.4-70')), isTrue);
  });

  test('the cap moves the width down, never up', () {
    // The direction is the point: the uncapped width is the conservative one,
    // and a row that flipped from fail to pass did so on the cap.
    final uncapped = _slab();
    final capped = _slab(c: 30);
    expect(capped.wkMm, lessThan(uncapped.wkMm));
    expect(capped.rhoR, greaterThan(uncapped.rhoR));
    expect(capped.sRmMm, lessThan(uncapped.sRmMm));
  });

  test('a cap that does not bite leaves 2.5 d\' standing', () {
    // A deep slab with a shallow neutral axis: (t - c)/3 = (600 - 20)/3 =
    // 193.3 mm, well over 2.5 d' = 75, so the uncapped value is the smaller.
    final r = crackWidth(
      CrackWidthInput(
        section: ExposureSection.second,
        fcu: 30,
        fy: 400,
        bMm: 1000,
        hMm: 600,
        coverMm: 25,
        barDiaMm: 10,
        barCount: 6,
        serviceMomentKnm: 12,
        igMm4: 1000 * 600 * 600 * 600 / 12,
        ytMm: 300,
        crackingMomentKnm: 10,
        steelStressMpa: 200,
        slab: true,
        slabNeutralAxisMm: 20,
      ),
    );
    expect(r.sRmMm, closeTo(209.15, 0.05));
  });
}
