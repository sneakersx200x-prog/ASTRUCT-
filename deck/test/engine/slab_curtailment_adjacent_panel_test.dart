// Item 3 of 6-2-1-2-3 compares two spans that are ADJACENT in the direction of
// the cut, and the row was comparing the short span of a panel with its own long
// span - two different directions of one bay, which are not adjacent at all.
//
// The old comparison read a 5 x 6 bay as exactly 20 % apart by construction, so
// every square-ish panel passed the condition by arithmetic rather than by
// geometry, and a 5 x 7 bay beside it would have refused a cut the clause
// allows. The neighbour is now taken off the panel grid, along the cut
// direction, and an edge bay with no neighbour beside it is a third state with
// its own sentence.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/slab/slab_clause_checks.dart';
import 'package:astruct/engine/design/slab/slab_panels_for_model.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/results/check.dart';

const LoadModel _loads = LoadModel(
  slabThicknessM: 0.14,
  concreteKnm3: 25,
  sdlKnm2: 3,
  liveKnm2: 2,
  wallKnm2: 0,
  wallHeightM: 0,
);

BuildingModel _model({required List<double> xSpans, List<double> ySpans = const <double>[6]}) {
  final Project project = Project(name: 'panels')
    ..setValue('slab', 'fcu', 30)
    ..setValue('slab', 'fy', 400)
    ..setValue('cover', 'slab', 20);
  return BuildingModel.forTests(
    xSpans: xSpans,
    ySpans: ySpans,
    floors: 3,
    loads: _loads,
    inputs: ProjectInputs(
      project: project,
      beamWidthMm: 250,
      columnLeastDimensionMm: 500,
    ),
  );
}

/// The curtailment row of one panel, with the adjacent span the app itself
/// passes: the same helper `checks_for_model` calls.
Check _row({
  required List<double> xSpans,
  List<double> ySpans = const <double>[6],
  required int which,
}) {
  final SlabPanels panels =
      slabPanelsForModel(_model(xSpans: xSpans, ySpans: ySpans));
  final SlabPanel p = panels.panels[which];
  return slabCurtailmentCheck(
    clearSpanMm: p.shortSpanM * 1000,
    adjacentSpanMm: adjacentSpanAlongCutMm(panels.panels, p),
    cutFromSupportFaceMm: 0,
    extensionIntoAdjacentMm: 0,
    curtailedFraction: 0,
  );
}

void main() {
  test('a 5 m bay beside a 7 m bay is 40 % apart: the cut is not permitted', () {
    final Check c = _row(xSpans: const <double>[5, 7], which: 0);
    expect(c.verdict, CheckVerdict.notApplicable);
    expect(c.noteEn, contains('none may be'));
    expect(c.noteEn, contains('40.0 %'));
  });

  test('a 5 m bay beside a 6 m bay is 20 %: permitted, none drawn', () {
    final Check c = _row(xSpans: const <double>[5, 6], which: 0);
    expect(c.noteEn, contains('would permit'));
    expect(c.noteEn, contains('20.0 %'));
  });

  test('a lone 5 x 7 bay has no neighbour, so the row decides nothing - the old '
      'comparison refused it at 40 %', () {
    // The old row compared this panel's own 5 m short span with its own 7 m long
    // span, read 40 % and refused a cut the clause never spoke about: a bay with
    // nothing beside it has no adjacent span at all.
    final Check c =
        _row(xSpans: const <double>[5], ySpans: const <double>[7], which: 0);
    expect(c.verdict, CheckVerdict.notApplicable);
    expect(c.noteEn, contains('no panel beside this one'));
    expect(c.noteEn, isNot(contains('not permitted')));
    expect(c.noteEn, isNot(contains('40.0 %')));
  });

  test('a bay with no panel beside it in the cut direction decides nothing', () {
    final Check c = _row(xSpans: const <double>[5], which: 0);
    expect(c.verdict, CheckVerdict.notApplicable);
    expect(c.noteEn, contains('no panel beside this one'));
    expect(c.noteEn, contains('nothing to compare'));
    expect(c.noteEn, isNot(contains('20.0 %')));
  });
}
