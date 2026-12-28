// بند ٥، ص.٦-٧ (PDF ١٩٨), in the list under 6-2-1-2-3 «التسليح» for the solid
// slab:
//
//   «٥. ألا تقل مساحة مقطع أسياخ التسليح السفلية والممتدة إلى الركائز عن ثلث
//    مساحة مقطع التسليح الموجب المستعمل في منتصف البحر.»
//
// A floor on what reaches the support, not a licence to cut. The tests hold the
// number, the boundary, the shortfall, and the fact that both designers carry
// it - a requirement an engine computes and nobody reads is the defect this
// clause was filed as.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_engine.dart';
import 'package:astruct/engine/design/slab/slab_support_bottom_steel.dart';
import 'package:astruct/engine/design/slab/slab_two_way.dart';

PanelResult _panel() => designOneWayPanel(
  spanM: 4.0,
  otherSpanM: 9.0,
  wu: 12.5,
  fcu: 30,
  fy: 400,
  thickness: 180,
  cover: 25,
  barDiameter: 12,
  continuity: 1,
);

void main() {
  test('the floor is a third of the mid-span positive steel', () {
    final SlabSupportBottomSteel c = slabSupportBottomSteel(
      midSpanPositiveMm2PerM: 900,
      providedAtSupportMm2PerM: 400,
    );
    expect(c.requiredMm2PerM, closeTo(300, 1e-9));
    expect(c.meets, isTrue);
    expect(c.shortfallMm2PerM, 0);
  });

  test('exactly a third meets, one hundredth below it does not', () {
    final SlabSupportBottomSteel at =
        slabSupportBottomSteel(
      midSpanPositiveMm2PerM: 900,
      providedAtSupportMm2PerM: 300,
    );
    expect(at.meets, isTrue);
    final SlabSupportBottomSteel under = slabSupportBottomSteel(
      midSpanPositiveMm2PerM: 900,
      providedAtSupportMm2PerM: 299.99,
    );
    expect(under.meets, isFalse);
    expect(under.shortfallMm2PerM, closeTo(0.01, 1e-9));
  });

  test('a short support line says how much it is short, in both languages', () {
    final SlabSupportBottomSteel c = slabSupportBottomSteel(
      midSpanPositiveMm2PerM: 900,
      providedAtSupportMm2PerM: 200,
    );
    expect(c.lineAr, contains('100.0'));
    expect(c.lineAr, contains('ناقص'));
    expect(c.lineEn, contains('short'));
    // The English line carries no Arabic letter: the report lays the two out
    // side by side and a mixed line reads as a sentence cut in two.
    expect(RegExp(r'[\u0600-\u06FF]').hasMatch(c.lineEn), isFalse);
  });

  test('no steel at mid-span asks for no support steel', () {
    final SlabSupportBottomSteel c = slabSupportBottomSteel(
      midSpanPositiveMm2PerM: 0,
      providedAtSupportMm2PerM: 0,
    );
    expect(c.requiredMm2PerM, 0);
    expect(c.meets, isTrue);
  });

  test('a negative area throws instead of returning a requirement', () {
    expect(
      () => slabSupportBottomSteel(
        midSpanPositiveMm2PerM: -1,
        providedAtSupportMm2PerM: 100,
      ),
      throwsArgumentError,
    );
  });

  test('the one-way panel carries the check, and it is met', () {
    final PanelResult p = _panel();
    expect(p.supportBottom, isNotNull);
    expect(p.supportBottom!.midSpanPositiveMm2PerM, p.asPos);
    expect(p.supportBottom!.requiredMm2PerM, closeTo(p.asPos / 3, 1e-9));
    expect(p.supportBottom!.meets, isTrue);
  });

  test('a welded mesh at the support is judged by the same third', () {
    // بند ٦: no separate rule for mesh, and no exemption.
    final SlabSupportBottomSteel mesh = slabWeldedMeshSupportBottomSteel(
      midSpanPositiveMm2PerM: 900,
      meshAtSupportMm2PerM: 250,
    );
    final SlabSupportBottomSteel bars = slabSupportBottomSteel(
      midSpanPositiveMm2PerM: 900,
      providedAtSupportMm2PerM: 250,
    );
    expect(mesh.requiredMm2PerM, bars.requiredMm2PerM);
    expect(mesh.meets, isFalse);
    expect(mesh.shortfallMm2PerM, closeTo(50, 1e-9));
  });

  test('the two-way design carries it in both directions', () {
    final TwoWayDesign? d = designTwoWaySolid(
      shortSpan: 4.0,
      longSpan: 5.0,
      wuKnm2: 12.5,
      wLiveKnm2: 3.0,
      wDeadKnm2: 6.5,
      fcu: 30,
      fy: 400,
      coverMm: 25,
      barMm: 12,
      shortContinuity: 1,
      longContinuity: 1,
    );
    expect(d, isNotNull);
    expect(d!.supportBottomShort, isNotNull);
    expect(d.supportBottomLong, isNotNull);
    expect(d.supportBottomShort!.midSpanPositiveMm2PerM, d.asPosShort);
    expect(d.supportBottomLong!.midSpanPositiveMm2PerM, d.asPosLong);
    expect(d.supportBottomShort!.meets, isTrue);
    expect(d.supportBottomLong!.meets, isTrue);
  });
}
