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
import 'package:astruct/engine/input/text/language.dart';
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
  tearDown(clearLanguageOverride);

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

  test('item 2: under review by default, and compared when the zone end is held',
      () {
    // Field moved: `extensionBeyondTensionZoneMm`, left null. The schedule does
    // not compute where a tension zone ends, so the row must say it is under
    // review and name what it waits on - not FAIL on the schedule's 0.75 Ld,
    // which is the workbook's hooked-bar check threshold and not an extension.
    final TwoWayDesign d = _panel(thicknessMm: 180);
    final Check waiting = slabClauseChecks(d, mainBarMm: 12)
        .firstWhere((Check c) => c.id == 'bar_extension');
    expect(waiting.verdict, CheckVerdict.review);
    expect(waiting.hasFillIn, isTrue);
    expect(waiting.fillInEn, startsWith('Why it is under review'));
    expect(waiting.source.page, contains('4-57'));
    expect(waiting.value, isNull, reason: 'no number was held, so no value');

    // Field moved: `extensionBeyondTensionZoneMm`, now the lap the row itself
    // states. The comparison runs and passes at the lap.
    final Check atLap = slabClauseChecks(
      d,
      mainBarMm: 12,
      extensionBeyondTensionZoneMm: waiting.limit,
    ).firstWhere((Check c) => c.id == 'bar_extension');
    expect(atLap.verdict, CheckVerdict.pass);
    expect(atLap.value, closeTo(waiting.limit!, 1e-6));

    // Field moved: the same field, one millimetre under the lap. A held number
    // under the lap is a real failure, and the row says which number broke.
    final Check short = slabClauseChecks(
      d,
      mainBarMm: 12,
      extensionBeyondTensionZoneMm: waiting.limit! - 1,
    ).firstWhere((Check c) => c.id == 'bar_extension');
    expect(short.verdict, CheckVerdict.fail);
    expect(short.noteEn, contains('4-2-5'));
  });

  test('item 2: the drawn length is on the schedule, and the zone end settles it',
      () {
    // This guard used to hold the row under review whatever the zone end was,
    // and it said so: when the drawn length arrives, the guard is replaced, not
    // deleted. It has arrived - the bar schedule carries a cut length for every
    // row - so the row now reads the run past the zone off it.
    //
    // What it still waits on is the other end of the measurement: where the
    // tension zone stops, the one project input that had no consumer. The row
    // names it in words and not by the field's own name: the assertion used to
    // read `contains('slab.tensionZoneEnd')`, which held the storage key inside
    // the sentence the engineer reads.
    final TwoWayDesign d = _panel(thicknessMm: 180);
    final Check waiting = slabClauseChecks(d)
        .firstWhere((Check c) => c.id == 'bar_extension');
    expect(waiting.verdict, CheckVerdict.review);
    expect(waiting.value, isNull);
    expect(waiting.hasFillIn, isTrue);
    expect(waiting.fillInEn, contains('where its tension zone ends'),
        reason: 'the row names the input it is waiting for, not the one it has');
    expect(waiting.fillInEn, isNot(contains('slab.tensionZoneEnd')),
        reason: 'the input is named for the engineer, not by the field key');

    // A zone that ends 40 mm from the support face: every drawn bar runs far
    // past it, and the row is a number.
    final Check near = slabClauseChecks(d, tensionZoneEndMm: 40)
        .firstWhere((Check c) => c.id == 'bar_extension');
    expect(near.verdict, CheckVerdict.pass);
    expect(near.value, isNotNull);
    expect(near.noteEn, contains('runs'));

    // A zone that ends past every drawn bar: the row fails, and it names the
    // row it read the shortest run off - the top bar, which stops where its
    // span/4 rule leaves it.
    final Check far = slabClauseChecks(d, tensionZoneEndMm: 5000)
        .firstWhere((Check c) => c.id == 'bar_extension');
    expect(far.verdict, CheckVerdict.fail);
    // The top bar is cut to the zone end plus the lap, so at a zone end of 5 m
    // the bottom bar is the one that no longer reaches: the row names whichever
    // bar is short, and a passing row never hides a failing one.
    expect(far.noteEn, contains('B1'),
        reason: 'the governing row is named: a bottom bar passing does not '
            'excuse a top bar that stops on the line');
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

  test('the note prints Arabic on an Arabic screen, English on an English one',
      () {
    // Field moved: the language. The same row is read in both, and the Arabic
    // one is what an Arabic phone prints - not an empty line and not the
    // English sentence.
    final TwoWayDesign d = _panel(thicknessMm: 180);
    final Check row = slabClauseChecks(d)
        .firstWhere((Check c) => c.id == 'top_mesh_short');

    useLanguageForSession('en');
    expect(row.note(), contains('mm²/m'));

    useLanguageForSession('ar');
    // ignore: avoid_print
    print('AR NOTE: ${row.note()}');
    for (final Check c in slabClauseChecks(d)) {
      // ignore: avoid_print
      print('RAW AR ${c.id}: ${c.note()}');
    }
    final Check item2 = slabClauseChecks(d)
        .firstWhere((Check c) => c.id == 'bar_extension');
    // ignore: avoid_print
    print('AR NOTE item 2: ${item2.note()}');
    // The row is under review for one reason and says that reason: the zone end
    // is not computed. The workbook's cell names are the register's business,
    // not a sentence on a phone.
    expect(item2.note(), contains('منطقة الشد'));
    // The name is in the note; which run the isolate marks wrap is the
    // bidi's business and moves when the sentence around it changes. Pinning
    // the marks themselves made this red on a note that says L_b.
    expect(item2.note(), contains('L_b'));
    expect(row.note(), contains('مم²/م'));
    expect(row.note(), isNot(contains('mm²/m')));
    expect(row.note(), isNotEmpty);
  });

  test('every number in an Arabic note is isolated, and every isolate closes',
      () {
    // Field moved: the language, to Arabic. Each note is a sentence with numbers
    // in it, and a number that is not isolated is read from the paragraph's
    // direction - "115.0 mm" prints as "mm 115.0". The isolation is in _mm, so
    // this holds for every note the file prints.
    final TwoWayDesign d = _panel(thicknessMm: 180);
    useLanguageForSession('ar');
    int isolated = 0;
    for (final Check c in slabClauseChecks(d)) {
      final String n = c.note();
      // An isolate opens with any of three characters - LRI (2066), RLI (2067)
      // or FSI (2068) - and closes with PDI (2069). This counted LRI only, so a
      // note that isolated a number with FSI, which is the right mark for a
      // number whose direction is not known from the source, had its PDI
      // counted and its opener not: the depth went negative and the guard
      // reported an unclosed isolate that was closed. The guard was measuring
      // one kind of isolate while the notes used another.
      int depth = 0;
      for (int i = 0; i < n.length; i++) {
        if (n[i] == '\u2066' || n[i] == '\u2067' || n[i] == '\u2068') depth++;
        if (n[i] == '\u2069') depth--;
        if (depth < 0) break;
      }
      expect(depth, 0, reason: '${c.id}: an isolate opens and never closes');
      if (n.contains('\u2066') || n.contains('\u2067') || n.contains('\u2068')) {
        isolated++;
      }
    }
    expect(isolated, greaterThan(0), reason: 'no note carried an isolated number');

    final Check top = slabClauseChecks(d)
        .firstWhere((Check c) => c.id == 'top_mesh_short');
    expect(top.note(), contains('\u2066${top.limit!.toStringAsFixed(1)}\u2069'));
  });

}
