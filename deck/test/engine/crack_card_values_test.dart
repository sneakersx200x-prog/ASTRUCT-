// The crack card prints the engine's numbers, not a second set of them.
//
// The card on the beam page is judged here against `crack_width.dart` called
// directly on the same section: the width, the limit and the ratio have to be
// the same three numbers, and the clause and page the row carries have to be
// the ones the engine cites. A card that computed its own width would pass a
// test of the engine and still print something else.
import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/design/beam/beam_crack.dart';
import 'package:astruct/engine/input/project/crack_section.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/tools/bar_schedule.dart';
import 'package:astruct/engine/input/tools/crack_width.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/crack_card.dart';
import 'package:astruct/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the card on a reference-building beam prints the numbers '
      'crack_width.dart returns when it is called directly', () {
    final AppState app = AppState();
    app.openProject(referenceProject());
    final reading = app.reading()!;
    // X1 is the line the crack check was corrected on: its service moment is
    // hogging, so the check stands on the top bars.
    final b = reading.beams.firstWhere((x) => x.line.name == 'X1');
    final design = b.design;
    final crack = design.design.crack;
    expect(crack, isNotNull, reason: 'X1 holds no crack check');
    expect(crack!.computed, isTrue,
        reason: 'the check was refused: ${crack.refusal?.key}');
    expect(crack.width, isNotNull, reason: 'X1 has no crack width to print');

    final bool onTop = design.inputs.serviceMomentHogging ?? false;
    final double barDiaMm =
        onTop ? design.inputs.topBarMm : design.inputs.bottomBarMm;
    final int barCount = barCountFor(
      onTop ? design.design.result!.asNegRight : design.design.result!.asPos,
      barDiaMm,
    );

    // The engine's own call, made here from the same section: this is the
    // reference the card is measured against.
    final CrackWidthResult direct = crackCheckForRectangularSection(
      section: design.inputs.exposureSection!,
      bMm: design.design.widthMm,
      hMm: design.design.depthMm,
      coverMm: design.inputs.coverMm,
      barDiaMm: barDiaMm,
      barCount: barCount,
      fcu: design.inputs.fcu,
      fy: design.inputs.fy,
      serviceMomentKnm: design.inputs.serviceMomentKnm!,
      ecMpa: crack.ecMpa!,
    );

    final CrackCardData card = crackCardFor(
      result: crack,
      widthMm: design.design.widthMm,
      depthMm: design.design.depthMm,
      coverMm: design.inputs.coverMm,
      barDiaMm: barDiaMm,
      barCount: barCount,
      fcu: design.inputs.fcu,
      fy: design.inputs.fy,
      serviceMomentKnm: design.inputs.serviceMomentKnm,
      section: design.inputs.exposureSection,
      elementId: b.line.name,
    );

    expect(card.computed, isTrue);
    expect(card.missing, isEmpty, reason: 'a computed check names no gap');
    expect(card.check.value, closeTo(direct.wkMm, 1e-12),
        reason: 'the card width is not the engine width');
    expect(card.check.limit, closeTo(direct.wMaxMm, 1e-12),
        reason: 'the card limit is not Table 4-12\'s');
    expect(card.ratio, closeTo(direct.wkMm / direct.wMaxMm, 1e-12),
        reason: 'the ratio is not the width over the limit');
    // The verdict is the comparison, and it is the engine's.
    expect(card.check.verdict,
        direct.passes ? CheckVerdict.pass : CheckVerdict.fail);
    // The source line every card carries: the clause, and the page the
    // equations are printed on.
    expect(card.check.source.reference, '4-3-2');
    expect(card.check.source.page, '4-67');
    expect(card.face, 'top (hogging)',
        reason: 'the face the moment was taken on is not on the card');
  });

  test('the reference building with no exposure class chosen: the card '
      'refuses for that one input, by the name the app asks it by', () {
    // One choice, two numbers. Take the class away and the crack check has no
    // limit to hold the width to; the cover table is refused by the same
    // absence. The card names the class once - not a section of table 4-11
    // beside it, which would be a second field for the same decision.
    final Project project = referenceProject();
    project.setValue('cover', kCrackSectionKey, '');
    final AppState app = AppState();
    app.openProject(project);
    final reading = app.reading()!;
    final b = reading.beams.firstWhere((x) => x.line.name == 'X1');
    final design = b.design;
    expect(projectExposureClass(project), isNull,
        reason: 'the fixture still holds an exposure class');

    final bool onTop = design.inputs.serviceMomentHogging ?? false;
    final double barDiaMm =
        onTop ? design.inputs.topBarMm : design.inputs.bottomBarMm;
    final int barCount = barCountFor(
      onTop ? design.design.result!.asNegRight : design.design.result!.asPos,
      barDiaMm,
    );

    final CrackCardData card = crackCardFor(
      result: design.design.crack,
      widthMm: design.design.widthMm,
      depthMm: design.design.depthMm,
      coverMm: design.inputs.coverMm,
      barDiaMm: barDiaMm,
      barCount: barCount,
      fcu: design.inputs.fcu,
      fy: design.inputs.fy,
      serviceMomentKnm: design.inputs.serviceMomentKnm,
      section: design.inputs.exposureSection ?? projectExposureClass(project),
      elementId: b.line.name,
    );

    expect(card.computed, isFalse, reason: 'a refused check is not computed');
    expect(card.check.verdict, CheckVerdict.notComputed);
    expect(card.check.value, isNull, reason: 'a refusal prints no width');
    expect(card.check.limit, isNull);
    expect(card.ratio, isNull, reason: 'no width and no limit is no ratio');
    // The one input that is gone, and only it: every other number on this beam
    // is entered, so a list with anything else in it is naming a gap that is
    // not there.
    expect(card.missing, <String>['the exposure condition, Table 4-11'],
        reason: 'the class is one input, named once');
    // The clause is still printed: the reader has to know what he is choosing
    // the class for.
    expect(card.check.source.reference, '4-3-2');
  });

  test('the durability class is not read as an exposure section: one is a '
      'classification of what attacks the concrete, the other of how exposed '
      'its tension face is', () {
    // A project that has chosen its durability class (tables 2-21 to 2-23) and
    // not its exposure section (table 4-11). The crack check has no limit to
    // hold a width to, and the card must say so: a conversion from one
    // classification to the other has no table behind it in this tree, and
    // choosing a section here would be the app deciding the engineer's
    // environment for him.
    final Project project = referenceProject();
    project.setValue('cover', kCrackSectionKey, '');
    project.setValue('cover', 'exposure', 'chlorides');
    expect(projectExposureClass(project), isNull,
        reason: 'the durability class was read as an exposure section');
  });
}
