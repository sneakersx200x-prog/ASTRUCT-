// Eq [6-35] reaches the design: the joint the model holds, not the table.
//
// The end-case tables print one alpha for the whole building, and until this
// route existed the columns page read them for every column whatever the frame
// was. These tests pin the three things that make the frame's ratio usable: it
// arrives on the row with its source, it travels with a config copied for
// another bar, and the page's cap is named when it is the cap that decides the
// length.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_checks.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';

BuildingModel _building() => BuildingModel.forTests(
  xSpans: const <double>[5, 5],
  ySpans: const <double>[6],
  floors: 3,
  inputs: ProjectInputs(project: Project(name: 'joints')),
);

ColumnsConfig _config({
  BraceState braceX = BraceState.unbraced,
  BraceState braceY = BraceState.unbraced,
}) => ColumnsConfig(
  fcu: 30,
  fy: 400,
  coverMm: 25,
  nFloors: 3,
  hGroundM: 3.5,
  hTypicalM: 3.0,
  beamMaxDepthMm: 700,
  braceX: braceX,
  braceY: braceY,
  // cl 6-4-2's five conditions: a direction stated braced without them stays
  // unknown, and an unknown direction has no design at all.
  braceWallsConcrete: true,
  braceSymmetric: true,
  braceNoLargeOpenings: true,
  braceNoSuddenStiffness: true,
  braceUniformLoads: true,
  topEndCase: ColumnEndCase.one,
  bottomEndCase: ColumnEndCase.one,
);

ColumnLocation _loc({int x = 0, int y = 0, double reaction = 900}) =>
    ColumnLocation(
      id: 1,
      xIndex: x,
      yIndex: y,
      type: ColumnType.corner,
      reactionKN: reaction,
      deadKN: reaction * 2 / 3,
      baseDeadKN: reaction * 2 / 3,
      mxKNm: 40,
      myKNm: 40,
    );

void main() {
  test('a design given the model reads the joint, one given none reads the table', () {
    final ColumnsDesign without =
        ColumnsDesign(_config(), <ColumnLocation>[_loc()]);
    final ColumnsDesign withModel =
        ColumnsDesign(_config(), <ColumnLocation>[_loc()], model: _building());

    expect(without.groups, isNotEmpty, reason: 'the table still designs');
    expect(withModel.groups, isNotEmpty, reason: 'the joint designs too');
    expect(without.groups.first.alphaFromFrame, isFalse,
        reason: 'no model: the end-case table, exactly as before');
    expect(withModel.groups.first.alphaFromFrame, isTrue);
    expect(withModel.groups.first.alphaTop, isNotNull);
    // The ratio is the page's range, 1 to 10, and the length follows it.
    expect(withModel.groups.first.alphaTop!,
        inInclusiveRange(kAlphaFullyFixed, kAlphaBaseNotDesignedForMoment));
    expect(withModel.groups.first.keUsed, isNotNull);
  });

  test('the row names the source, the ratio and the length it produced', () {
    final ColumnsDesign d =
        ColumnsDesign(_config(), <ColumnLocation>[_loc()], model: _building());
    final List<ColumnCheck> rows =
        columnChecks(d.groups.first, lambdaLimit: d.config.lambdaLimit!);
    final ColumnCheck row = rows.firstWhere((r) => r.id == 'alpha_joint');
    expect(row.value, d.groups.first.alphaTop);
    expect(row.limit, kAlphaBaseNotDesignedForMoment);
    expect(row.verdict, isNot(CheckVerdict.notComputed),
        reason: 'the row carries a number, so it is not "not computed"');
    expect(row.note(), contains('6-35'));
    expect(row.note(), contains(d.groups.first.keUsed!.toStringAsFixed(3)));
    // A design with no model has no such row: nothing measured, nothing said.
    final ColumnsDesign plain =
        ColumnsDesign(_config(), <ColumnLocation>[_loc()]);
    expect(
      columnChecks(plain.groups.first, lambdaLimit: plain.config.lambdaLimit!)
          .map((ColumnCheck r) => r.id),
      isNot(contains('alpha_joint')),
    );
  });

  test('in a braced building the cap is named when the cap is what governs', () {
    // A heavy column on light beams: the joint's ratio runs past 4, and 6-33
    // does not let H0/H pass the clear height. The row must say the cap
    // governs rather than name a joint number the length does not follow.
    final ColumnsDesign d = ColumnsDesign(
      _config(braceX: BraceState.braced, braceY: BraceState.braced),
      <ColumnLocation>[_loc(reaction: 9000)],
      model: _building(),
    );
    expect(d.groups, isNotEmpty);
    final ColumnGroupResult g = d.groups.first;
    expect(g.alphaTop!, greaterThanOrEqualTo(4));
    expect(g.alphaCapGoverns, isTrue);
    expect(g.keUsed, closeTo(1.0, 1e-9),
        reason: '6-33 caps a braced column at H0 = H');
    final ColumnCheck row = columnChecks(g, lambdaLimit: d.config.lambdaLimit!)
        .firstWhere((ColumnCheck r) => r.id == 'alpha_joint');
    expect(row.verdict, CheckVerdict.review);
  });

  test('the joint travels with a config copied for another bar', () {
    final ColumnsConfig c = _config().withJointAlpha(top: 3.4, bottom: 3.4);
    final ColumnsConfig other = c.withBarDiameter(20);
    expect(other.alphaTop, 3.4,
        reason: 'a copy that dropped the joint would design the next bar on '
            'the table and the row would show the first');
    expect(other.alphaFromFrame, isTrue);
    expect(other.effectiveLengthX.ratio, c.effectiveLengthX.ratio);
  });
}
