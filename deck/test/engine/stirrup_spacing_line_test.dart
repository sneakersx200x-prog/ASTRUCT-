// The stirrup row says which number set the spacing.
//
// A beam at 180 per cent of q_cu printed its stirrups as "200 / 200" - the
// spacing against the maximum - and that pair has three different meanings
// behind it:
//
//   * the shear asks 604 mm and the 200 mm clause maximum governs, so the links
//     sit three times closer than the shear needs;
//   * the shear asks 175 mm and its own requirement governs, inside the maximum;
//   * the concrete alone carries the shear, no spacing is asked for at all, and
//     200 mm is the minimum shear reinforcement at the maximum spacing. The
//     engine's own sCalc is the guard 9999 there, and a guard that prints as a
//     spacing is a number a reader can take for a design.
//
// All three printed the same two numbers, so a reader - this one included -
// read the first as a requirement sitting exactly on its limit. The row now
// names the number that governed and prints the requirement beside the maximum.
//
// The clause behind the maximum is cl 4-2-2-1-6 branch و, printed p.4-23
// (PDF 103), read on the page at 600 dpi: «يجب ألا تزيد المسافة الأفقية بين
// الكانات الرأسية على ٢٠٠ مم في اتجاه المحور».

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/beam_design.dart';
import 'package:astruct/engine/design/beam/beam_engine.dart';
import 'package:astruct/engine/design/loads/beam_loads.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';

/// A section designed on the shear handed in, with nothing else moving: the
/// search in [designBeamLine] grows the depth until the shear is comfortable,
/// so the branch where the requirement governs is only reachable here.
BeamResult _section({required double qSupportKN, double depthMm = 400}) =>
    designBeam(
      width: 250,
      depth: depthMm,
      fcu: 25,
      fy: 420,
      fys: 420,
      cover: 25,
      bottomBar: 16,
      topBar: 16,
      stirrup: 10,
      stirrupBar: 10,
      stirrupLegs: 2,
      muPos: 50,
      muNegLeft: 40,
      muNegRight: 40,
      qSupport: qSupportKN,
    );

void main() {
  test('the maximum governs and the requirement is printed beside it', () {
    // q = 160.6 x 1000 / (250 x 357) = 1.80 N/mm2 against q_cu 0.49, so the
    // stirrups carry the excess and ask 157.1 x 365.2 / ((1.80 - 0.49) x 250)
    // = 175 mm - inside the maximum, and that is the branch below. This one is
    // the building's own case, where the requirement is far above the maximum.
    final BeamResult r = _section(qSupportKN: 35);
    expect(r.q, lessThanOrEqualTo(r.qcu), reason: 'the concrete alone carries it here');
    expect(r.stirrupGovernor, 'minimum');
    expect(r.stirrupSpacingLine,
        contains('minimum shear reinforcement at the maximum spacing'));
    expect(r.stirrupSpacingLine, contains('${r.sMax.toStringAsFixed(0)} mm'));
    expect(r.stirrupSpacingLine, isNot(contains('times closer')));
  });

  test('the shear requirement governs inside the maximum, and says so', () {
    final BeamResult r = _section(qSupportKN: 160.6);
    expect(r.q, greaterThan(r.qcu));
    expect(r.sCalc, lessThan(r.sMax),
        reason: 'the requirement is inside the cap, so the requirement governs');
    expect(r.stirrupGovernor, 'shear');
    expect(r.stirrupSpacingLine,
        contains('the shear asks ${r.sCalc.toStringAsFixed(0)} mm and that governs'));
    // The spacing that is printed must be a whole millimetre and never wider
    // than the one the check was made on: it is floored once, where it is
    // decided, and the row, the count, the weight and the drawing all take
    // that number. 175.2314 is a number no fixer can set out; 175 is the same
    // requirement, rounded down, which is the safe side of it.
    expect(r.sCalc, closeTo(175.23140529287522, 1e-9));
    expect(r.sSupport, r.sCalc.floorToDouble());
    expect(r.sSupport, 175.0);
    expect(r.sSupport, lessThanOrEqualTo(r.sCalc));
  });

  test('the maximum governs a beam at 180 per cent of q_cu, and prints the '
      'requirement beside it', () {
    // The reference building's Y lines: a 250 x 600 at q 0.89 against q_cu
    // 0.49 asks for 566 mm and sits at the 200 mm maximum.
    final Project p = Project(name: 'shear line')
      ..setValue('slab', 'fcu', 25)
      ..setValue('slab', 'fy', 420);
    final BuildingModel m = BuildingModel.forTests(
      xSpans: const <double>[4, 4, 4],
      ySpans: const <double>[5.5, 5.5],
      floors: 5,
      inputs: ProjectInputs(
        project: p,
        beamWidthMm: 250,
        columnLeastDimensionMm: 500,
      ),
    );
    final BeamLine y2 = m.beamLines.firstWhere((BeamLine l) => l.plainName == 'Y2');
    final BeamDesign design = designBeamLineWithLoads(m, y2)!.design;
    final BeamResult r = design.result!;

    expect(r.q, greaterThan(r.qcu));
    expect(r.sCalc, greaterThan(r.sMax));
    expect(design.stirrupSpacingMm, r.sMax,
        reason: 'the maximum is what the row prints, so the row must say so');
    expect(design.stirrupGovernor, 'maximum');
    expect(
      design.shearLine,
      contains('the shear asks ${r.sCalc.toStringAsFixed(0)} mm'),
      reason: 'the requirement is the number the reader cannot see today',
    );
    expect(design.shearLine, contains('${r.sMax.toStringAsFixed(0)} mm maximum'));
    expect(design.shearLine, contains('cl 4-2-2-1-6-'));
    expect(design.shearLine, contains('times closer than the shear needs'));
  });

  test('a beam whose concrete alone carries the shear does not print a '
      'requirement it never computed', () {
    final Project p = Project(name: 'minimum')
      ..setValue('slab', 'fcu', 25)
      ..setValue('slab', 'fy', 420);
    final BuildingModel m = BuildingModel.forTests(
      xSpans: const <double>[6],
      ySpans: const <double>[6],
      floors: 2,
      inputs: ProjectInputs(
        project: p,
        beamWidthMm: 250,
        columnLeastDimensionMm: 400,
      ),
    );
    final BeamLine line = m.beamLines.first;
    final BeamDesign design =
        designBeamLineWithLoads(m, line, designLoadOverride: 40)!.design;
    final BeamResult r = design.result!;
    expect(r.q, lessThanOrEqualTo(r.qcu));
    expect(design.stirrupSpacingMm, r.sMax);
    expect(design.shearLine, contains('minimum shear reinforcement at the maximum spacing'));
    expect(design.shearLine, contains('the shear asks for no spacing'));
    expect(design.shearLine, isNot(contains('times closer')));
  });
}
