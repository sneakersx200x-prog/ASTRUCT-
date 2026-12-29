// Item 9 of clause 6-2-1-2-3 as a check, not as a number the design keeps to
// itself.
//
// The panel's design has computed the top mesh since `f79e0521`, and no row
// carried it: a 180 mm panel read green with no top mesh at all. Each test
// below names the field it moves and why, because a test that only says a
// verdict proves nothing about what produced it.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_clause_checks.dart';
import 'package:astruct/engine/design/slab/slab_top_mesh.dart';
import 'package:astruct/engine/design/slab/slab_two_way.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/source_ref.dart';

/// A 5.0 x 4.0 m panel, fcu 25, fy 400, cover 25, 12 mm bars, continuous one
/// edge each way. The thickness is overridden per test: the field moved is
/// `thicknessOverrideMm`, because the thickness is what decides whether item 9
/// reaches the panel at all.
TwoWayDesign _panel({double thicknessMm = 180}) => designTwoWaySolid(
      shortSpan: 4.0,
      longSpan: 5.0,
      wuKnm2: 12.0,
      wDeadKnm2: 6.0,
      wLiveKnm2: 2.0,
      fcu: 25,
      fy: 400,
      coverMm: 25,
      barMm: 12,
      shortContinuity: 1,
      longContinuity: 1,
      thicknessOverrideMm: thicknessMm,
    )!;

void main() {
  test('a 180 mm panel with no top mesh placed fails item 9 in both directions',
      () {
    // Field moved: nothing but the thickness override (180). No top mesh is
    // placed, which is the app's present state - the schedule draws none.
    final TwoWayDesign d = _panel(thicknessMm: 180);
    final List<Check> checks = slabClauseChecks(d)
        .where((Check c) => c.id.startsWith('top_mesh'))
        .toList();

    expect(checks.length, 2, reason: 'one row per direction');
    for (final Check c in checks) {
      expect(c.verdict, CheckVerdict.fail,
          reason: '${c.id}: a 180 mm slab with no top mesh is over the clause, '
              'not green');
      expect(c.value, 0);
      expect(c.limit, greaterThan(0));
      expect(c.limit, greaterThanOrEqualTo(5 * 3.141592653589793 * 8 * 8 / 4 - 1e-6),
          reason: 'the floor is five 8 mm bars a metre: 251.3 mm²/m');
    }
    // The two directions are separate rows: a panel can pass in one and fail
    // in the other, and one row for both would hide that.
    expect(checks.map((Check c) => c.id).toSet(), {'top_mesh_short', 'top_mesh_long'});
  });

  test('at 160 mm exactly the clause does not reach the panel', () {
    // Field moved: the thickness override, 180 -> 160. The clause says
    // «أكبر من ١٦٠», so a panel at 160 is outside it and the row says so
    // instead of passing or failing a requirement that does not apply.
    final List<Check> checks = slabClauseChecks(_panel(thicknessMm: 160))
        .where((Check c) => c.id.startsWith('top_mesh'))
        .toList();
    expect(checks, hasLength(2));
    for (final Check c in checks) {
      expect(c.verdict, CheckVerdict.notApplicable);
      expect(c.limit, 160);
    }
  });

  test('a mesh at the required area passes, and one under it fails', () {
    // Field moved: `topMeshShortMm2PerM` / `topMeshLongMm2PerM`, from nothing
    // placed to the area the row itself states. The requirement is read off the
    // row rather than typed here, so the test follows the clause's own number.
    final TwoWayDesign d = _panel(thicknessMm: 180);
    final double needShort = d.topMeshShort!.requiredMm2PerM;
    final double needLong = d.topMeshLong!.requiredMm2PerM;

    final List<Check> at = slabClauseChecks(
      d,
      topMeshShortMm2PerM: needShort,
      topMeshLongMm2PerM: needLong,
    ).where((Check c) => c.id.startsWith('top_mesh')).toList();
    expect(at.map((Check c) => c.verdict), everyElement(CheckVerdict.pass));

    final List<Check> under = slabClauseChecks(
      d,
      topMeshShortMm2PerM: needShort - 1,
      topMeshLongMm2PerM: needLong - 1,
    ).where((Check c) => c.id.startsWith('top_mesh')).toList();
    expect(under.map((Check c) => c.verdict), everyElement(CheckVerdict.fail));
  });

  test('the row names the floor that governed, and both numbers behind it', () {
    // Field moved: none - this is the 180 mm panel at its own load. The point
    // is the sentence: on a slab the 5 phi 8 floor is what holds the number
    // (a fifth of the minimum steel is far below it), and a row that printed
    // the area alone would leave the reader guessing which floor set it. The
    // share overtaking the floor is proved at the function in
    // test/engine/slab_top_mesh_absolute_test.dart, where a main steel above
    // 1,256 mm2/m can be built without a panel that no building has.
    final TwoWayDesign d = _panel(thicknessMm: 180);
    final SlabTopMeshRequirement req = d.topMeshShort!;
    expect(req.fractionGoverns, isFalse,
        reason: 'a 180 mm slab at 12 kN/m2 is held by the floor');

    final Check row = slabClauseChecks(d).firstWhere((Check c) => c.id.startsWith('top_mesh'));
    expect(row.verdict, CheckVerdict.fail);
    expect(row.noteEn, contains('floor governs'));
    expect(row.noteEn, contains(req.floorMm2PerM.toStringAsFixed(1)));
    expect(row.noteEn, contains(req.mainMm2PerM.toStringAsFixed(1)));
  });

  test('the row carries the clause and the page it is printed on', () {
    final Check c = slabClauseChecks(_panel()).firstWhere((Check x) => x.id.startsWith('top_mesh'));
    expect(c.source.kind, SourceKind.code);
    expect(c.source.reference, '6-2-1-2-3 item 9');
    expect(c.source.page, '6-7');
    expect(c.evidence, CheckEvidence.code);
  });
  // ---- item 5 -------------------------------------------------------------

  test('item 5: the bottom mat that reaches the supports is held to a third', () {
    // Field moved: `bottomAtSupportsShortMm2PerM`, from the whole positive
    // area (what the schedule draws today - a bottom bar is span + 2 x 0.75 Ld,
    // hooked both ends, so every bottom bar reaches the support) down to a
    // curtailed mat that leaves less than a third.
    final TwoWayDesign d = _panel(thicknessMm: 180);
    final double third = d.asPosShort / 3;

    final Check full = slabClauseChecks(d)
        .firstWhere((Check c) => c.id == 'bottom_at_supports_short');
    expect(full.verdict, CheckVerdict.pass);
    expect(full.limit, closeTo(third, 1e-9));
    expect(full.value, d.asPosShort);

    final Check cut = slabClauseChecks(d, bottomAtSupportsShortMm2PerM: third - 1)
        .firstWhere((Check c) => c.id == 'bottom_at_supports_short');
    expect(cut.verdict, CheckVerdict.fail,
        reason: 'a curtailment that leaves under a third is over the clause');
    expect(cut.source.reference, '6-2-1-2-3 item 5');
    expect(cut.source.page, '6-7');
  });

  // ---- item 3 -------------------------------------------------------------

  test('item 3: nothing curtailed is not applicable, and a bad cut is refused',
      () {
    // Field moved: `curtailedFraction`, from 0 (what the schedule draws today -
    // the whole bottom mat) to half the main steel, which is what the item
    // permits. The row must say "nothing is cut" rather than pass a cut that
    // does not exist.
    // Spans 4.0 and 4.5 m: 11.1 % apart, inside the 20 % the item allows. The
    // 5.0 m panel the other tests use is 25 % apart, and item 3 refuses a cut
    // on it outright - which is the assertion further down.
    final TwoWayDesign d = designTwoWaySolid(
      shortSpan: 4.0,
      longSpan: 4.5,
      wuKnm2: 12.0,
      wDeadKnm2: 6.0,
      wLiveKnm2: 2.0,
      fcu: 25,
      fy: 400,
      coverMm: 25,
      barMm: 12,
      shortContinuity: 1,
      longContinuity: 1,
      thicknessOverrideMm: 180,
    )!;
    final Check none = slabClauseChecks(d)
        .firstWhere((Check c) => c.id == 'curtailment');
    expect(none.verdict, CheckVerdict.notApplicable);
    expect(none.source.reference, '6-2-1-2-3 item 3');
    expect(none.source.page, '6-7');

    // Field moved: the cut's distance from the support face, to a fifth of the
    // clear span - the item's own number, computed here rather than typed.
    final double clearMm = d.shortSpan * 1000;
    final double fifth = clearMm / 5;
    final double quarter = (d.shortSpan > d.longSpan ? d.shortSpan : d.longSpan) * 1000 / 4;
    final Check good = slabClauseChecks(
      d,
      curtailedFraction: 0.5,
      cutFromSupportFaceMm: fifth,
      extensionIntoAdjacentMm: quarter,
    ).firstWhere((Check c) => c.id == 'curtailment');
    expect(good.verdict, CheckVerdict.pass);
    expect(good.limit, closeTo(fifth, 1e-6));

    // Field moved: the cut point, one millimetre nearer the support than the
    // fifth. A cut inside the fifth is the defect the item exists to stop.
    final Check early = slabClauseChecks(
      d,
      curtailedFraction: 0.5,
      cutFromSupportFaceMm: fifth - 1,
      extensionIntoAdjacentMm: quarter,
    ).firstWhere((Check c) => c.id == 'curtailment');
    expect(early.verdict, CheckVerdict.fail);
    expect(early.noteEn, contains('fifth'));

    // Field moved: `ordinaryLoading`, false. The item permits the cut under
    // ordinary loading only.
    // Field moved: the panel back to 4.0 x 5.0 m, 25 % apart. The item allows
    // the cut only where the spans are within 20 %.
    final TwoWayDesign wide = _panel(thicknessMm: 180);
    final Check wideGap = slabClauseChecks(
      wide,
      curtailedFraction: 0.5,
      cutFromSupportFaceMm: wide.shortSpan * 1000 / 5,
      extensionIntoAdjacentMm: wide.longSpan * 1000 / 4,
    ).firstWhere((Check c) => c.id == 'curtailment');
    expect(wideGap.verdict, CheckVerdict.fail);
    expect(wideGap.noteEn, contains('20 %'));

    final Check unusual = slabClauseChecks(
      d,
      curtailedFraction: 0.5,
      cutFromSupportFaceMm: fifth,
      extensionIntoAdjacentMm: quarter,
      ordinaryLoading: false,
    ).firstWhere((Check c) => c.id == 'curtailment');
    expect(unusual.verdict, CheckVerdict.fail);
    expect(unusual.noteEn, contains('not ordinary'));
  });

  // ---- items 2, 6 and 8 ---------------------------------------------------

  test('item 2: the extension past the tension zone is held to the 4-2-5 lap',
      () {
    // Field moved: `extensionBeyondTensionZoneMm`, from what the drawing gives
    // (0.75 of the workbook's ladder: 40 d or 300 mm) to the lap the code puts
    // on the bar. The default is the schedule's own extension, so the row the
    // app makes today is the one under test.
    final TwoWayDesign d = _panel(thicknessMm: 180);
    final Check drawn = slabClauseChecks(d, mainBarMm: 12)
        .firstWhere((Check c) => c.id == 'bar_extension');
    expect(drawn.source.page, contains('4-57'));
    expect(drawn.limit, greaterThan(0));
    // The workbook credits 0.75 of max(40 d, 300) = 0.75 x 480 = 360 mm; the
    // code's tension lap on a 12 mm deformed bar in fcu 25 is well over it.
    expect(drawn.value, closeTo(360, 1e-6));
    expect(drawn.verdict, CheckVerdict.fail,
        reason: 'a 0.75 L_d hook credit is not the lap length 4-2-5 asks for');

    // Field moved: the extension, up to the lap the row itself states. At the
    // lap the row passes, which proves the comparison and not just the red.
    final Check atLap = slabClauseChecks(
      d,
      mainBarMm: 12,
      extensionBeyondTensionZoneMm: drawn.limit,
    ).firstWhere((Check c) => c.id == 'bar_extension');
    expect(atLap.verdict, CheckVerdict.pass);
  });

  test('item 8: 6 mm straight, 8 mm bent, and the exemptions', () {
    // Field moved: `mainBarMm`, from 12 down to 5. A 5 mm main bar is under
    // both floors.
    final TwoWayDesign d = _panel(thicknessMm: 180);
    final Check five = slabClauseChecks(d, mainBarMm: 5)
        .firstWhere((Check c) => c.id == 'min_bar_diameter');
    expect(five.verdict, CheckVerdict.fail);
    expect(five.limit, 6);

    // Field moved: `bentUpBars`, true. The floor rises to 8 mm, so a 7 mm bar
    // that passed as a straight bar fails as a bent-up one.
    final Check sevenStraight = slabClauseChecks(d, mainBarMm: 7)
        .firstWhere((Check c) => c.id == 'min_bar_diameter');
    expect(sevenStraight.verdict, CheckVerdict.pass);
    final Check sevenBent = slabClauseChecks(d, mainBarMm: 7, bentUpBars: true)
        .firstWhere((Check c) => c.id == 'min_bar_diameter');
    expect(sevenBent.verdict, CheckVerdict.fail);
    expect(sevenBent.limit, 8);

    // Field moved: `mesh`, true. The item exempts mesh, so the floor does not
    // reach a 5 mm mesh bar.
    final Check mesh = slabClauseChecks(d, mainBarMm: 5, mesh: true)
        .firstWhere((Check c) => c.id == 'min_bar_diameter');
    expect(mesh.verdict, CheckVerdict.notApplicable);
  });

  test('item 6: the mesh route, and the bar route it does not reach', () {
    // Field moved: `mesh`, from false (the app places bars) to true. With bars
    // the row says the item does not reach the slab; with mesh it is judged by
    // item 5's third.
    final TwoWayDesign d = _panel(thicknessMm: 180);
    final Check bars = slabClauseChecks(d)
        .firstWhere((Check c) => c.id == 'mesh_route');
    expect(bars.verdict, CheckVerdict.notApplicable);

    final Check meshFull = slabClauseChecks(d, mesh: true)
        .firstWhere((Check c) => c.id == 'mesh_route');
    expect(meshFull.verdict, CheckVerdict.pass,
        reason: 'the whole positive area reaches the supports');

    // Field moved: `bottomAtSupportsShortMm2PerM` on the mesh route, down to
    // under a third - which is what item 6 holds the mesh to.
    final Check meshCut = slabClauseChecks(
      d,
      mesh: true,
      bottomAtSupportsShortMm2PerM: d.asPosShort / 3 - 1,
    ).firstWhere((Check c) => c.id == 'mesh_route');
    expect(meshCut.verdict, CheckVerdict.fail);
    expect(meshCut.source.reference, '6-2-1-2-3 item 6');
  });

}
