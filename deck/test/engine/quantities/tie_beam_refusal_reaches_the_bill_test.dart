// A tie the engine refuses must leave a line in the bill, with its own reason.
//
// The engine now refuses a seismic project's tie beam: it carries a tensile
// force ECP 201 8-8-2-6 asks for and no analysis here produces it. The first
// version of that refusal put the sentence in `refused`, which `designed` does
// not read, so the bill took the "the design produced no run" branch and told
// the engineer that no two footings face each other closely enough - a reason
// for a fact that was not true. A family that disappears, and a family that
// explains itself with the wrong sentence, are the same defect: the reader
// cannot act on either.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/foundation/tie_beam_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/quantities/concrete_quantities.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';

void main() {
  final BuildingModel model = BuildingModel.forTests(
    xSpans: const <double>[5, 5],
    ySpans: const <double>[6],
    floors: 1,
    columnSideM: 0.4,
    inputs: ProjectInputs(project: Project(name: 'ties')),
  );

  const ColumnsConfig columns = ColumnsConfig(
    brace: BraceState.unbraced,
    coverMm: 25,
    fcu: 30,
    fy: 400,
    nFloors: 1,
    topEndCase: ColumnEndCase.one,
    bottomEndCase: ColumnEndCase.one,
  );

  const FootingsConfig footings = FootingsConfig(
    qAllow: 250,
    foundingDepth: 1.5,
    fcu: 30,
    fy: 400,
    serviceRatio: 1.4,
    soilDensity: 18,
    concreteDensity: 25,
  );

  TieBeamDesign refused() => designTieBeams(
    const <TieBeamPoint>[],
    config: const TieBeamConfig(fcu: 30, fy: 400),
    seismic: true,
  );

  test('the refused tie is not a design, and it says which refusal it is', () {
    final TieBeamDesign d = refused();
    expect(d.designed, isFalse);
    expect(d.refusal, isNotNull);
    expect(d.refusal!.contains('8-8-2-6'), isTrue);
  });

  test('the bill line keeps the refusal sentence and not another one', () {
    final ConcreteQuantities q = ConcreteQuantities.of(
      model: model,
      columns: ColumnsDesign(columns, const []),
      footings: FootingsDesign(footings, const []),
      tieBeams: refused(),
    );
    final ConcretePart? ties = q.byId('tie_beams');
    expect(ties, isNotNull, reason: 'the tie family left the bill');
    expect(ties!.volumeM3, isNull);
    expect(ties.designed, isFalse);
    expect(ties.missing!.contains('8-8-2-6'), isTrue,
        reason: 'the bill explains the refusal with: ${ties.missing}');
    expect(ties.missing!.contains('no two footings face each other'), isFalse);
  });
}
