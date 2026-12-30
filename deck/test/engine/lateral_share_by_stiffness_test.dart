// 8-7-3-2-3 item 5, printed p.138: the storey force distributes over the
// elements that resist it by their actual stiffness, not equally.
//
// An equal share gives a 600 mm column and a 500 mm one the same force. The
// stiffer element takes 2.07 times what the other takes, and a design that
// hands them the same number is under the stiffer one and over the other.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/frame/frame3d.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/tools/column_sections.dart';
import 'package:astruct/engine/results/lateral_cases.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

BuildingModel _model() {
  final Project p = Project(name: 'lateral share');
  p.put(StorageKey.slabFcu, 30);
  p.put(StorageKey.slabFy, 400);
  return BuildingModel.forTests(
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: 5,
    storeyHeightM: 3.2,
    storeyHeights: const <double>[3.2, 3.2, 3.2, 3.2, 3.2],
    columnSideM: 0.5,
    beamWidthM: 0.25,
    slabThicknessM: 0.14,
    inputs: ProjectInputs(
      project: p,
      beamWidthMm: 250,
      columnLeastDimensionMm: 500,
    ),
  );
}

const LateralCase _case = LateralCase(
  name: 'push',
  axis: 'x',
  storeyForcesKN: <double>[100, 100, 100, 100, 100],
);

void main() {
  test('equal columns take equal shares, and they sum to the storey force', () {
    final BuildingModel model = _model();
    final ModelFrame3 probe = frame3ForModel(model, fcuMpa: 30);
    final List<Frame3Load> loads =
        lateralLoads(model, probe, _case, 1.0);
    expect(loads.length, 12 * 5);
    // The first storey's twelve columns: 100 kN shared equally, 8.333 each.
    for (final Frame3Load f in loads.take(12)) {
      expect(f.fx.abs(), closeTo(100 / 12, 1e-9));
    }
    final double sum = loads
        .take(12)
        .fold<double>(0, (double a, Frame3Load f) => a + f.fx.abs());
    expect(sum, closeTo(100, 1e-9), reason: 'no element may go missing');
  });

  test('a stiffer column takes more, by the ratio of its own stiffness', () {
    final BuildingModel model = _model();
    final ModelFrame3 probe = frame3ForModel(model, fcuMpa: 30);
    // C1 at 600 mm and the rest at 500: I goes as the side to the fourth, so
    // C1 takes (600/500)^4 = 2.0736 times what a 500 column takes.
    final Map<String, int> sides = <String, int>{
      columnSectionKey('C1', 0, 3): 600,
    };
    final List<Frame3Load> loads =
        lateralLoads(model, probe, _case, 1.0, columnSideMmByCode: sides);
    final double stiff = loads.first.fx.abs();
    final double other = loads[1].fx.abs();
    expect(stiff / other, closeTo(2.0736, 1e-6));
    final double sum = loads
        .take(12)
        .fold<double>(0, (double a, Frame3Load f) => a + f.fx.abs());
    expect(sum, closeTo(100, 1e-9));
    // And the equal share is what it is not: 8.333 for both.
    expect((stiff - other).abs(), greaterThan(1.0));
  });

  test('the row reads the same shares the frame is loaded with', () {
    final BuildingModel model = _model();
    final ModelFrame3 probe = frame3ForModel(model, fcuMpa: 30);
    final Map<String, int> sides = <String, int>{
      columnSectionKey('C1', 0, 3): 600,
    };
    final List<LateralElementShare> shares =
        lateralShares(model, probe, _case, columnSideMmByCode: sides);
    expect(shares.length, 60);
    final List<LateralElementShare> first =
        shares.where((LateralElementShare e) => e.storey == 1).toList();
    expect(first.length, 12);
    // One place computes it: the row's shares are the frame's loads.
    final List<Frame3Load> loads =
        lateralLoads(model, probe, _case, 1.0, columnSideMmByCode: sides);
    for (var i = 0; i < first.length; i++) {
      expect(first[i].shareKN, closeTo(loads[i].fx.abs(), 1e-9));
    }
    expect(
      first.fold<double>(0, (double a, LateralElementShare e) => a + e.shareKN),
      closeTo(first.first.totalKN, 1e-9),
    );
  });

  test('a wall is not in the distribution, and the model says so', () {
    // The wall's tL3/h3 is 1.648 against 0.000159 for a column: including it
    // would hand it 99.9 % of the storey and leave the frame, which is the
    // only thing solved, carrying 0.1 %. Until the wall is a member of the
    // frame it stays out, and the row says why.
    final BuildingModel bare = _model();
    final BuildingModel walled = BuildingModel.forTests(
      xSpans: bare.xSpans,
      ySpans: bare.ySpans,
      floors: bare.floors,
      storeyHeightM: bare.storeyHeightM,
      storeyHeights: bare.storeyHeights,
      columnSideM: bare.columnSideM,
      beamWidthM: bare.beamWidthM,
      slabThicknessM: bare.slabThicknessM,
      walls: const <WallNode>[
        WallNode(
          id: 'W1',
          x0: 0,
          y0: 0,
          x1: 6,
          y1: 0,
          thicknessM: 0.25,
          heightM: 3.2,
        ),
      ],
      inputs: bare.inputs,
    );
    final List<LateralElementShare> a =
        lateralShares(bare, frame3ForModel(bare, fcuMpa: 30), _case);
    final List<LateralElementShare> b =
        lateralShares(walled, frame3ForModel(walled, fcuMpa: 30), _case);
    expect(b.length, a.length, reason: 'a wall is not an element of the frame');
    for (var i = 0; i < a.length; i++) {
      expect(b[i].shareKN, closeTo(a[i].shareKN, 1e-12));
    }
    expect(kWallNotInTheFrameNote, contains('99.9'));
  });
}
