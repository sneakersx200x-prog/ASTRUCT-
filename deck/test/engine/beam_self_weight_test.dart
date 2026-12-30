// A beam weighs its own section.
//
// `computeFrameLoads` took the self weight of every line from
// `model.beamDepthM`, the deepest line in the building: one number for the
// whole model. Two things followed, both silent:
//
//   * a 5 m beam got heavier the moment a 12 m beam appeared in the same plan,
//     and the frame carried a load on a member that does not have it;
//   * the number was never the beam's own section, so the frame's dead load was
//     the building's heaviest beam repeated on every line.
//
// The two states are kept apart, the way the load chain keeps them: a line that
// has a design weighs the depth the design gave it, and a line that has none
// yet weighs the provisional depth and is named in
// `FrameLoadResult.provisionalSelfWeightLines`. A provisional weight is a
// number the frame can be solved on; it is not the beam's own weight, and the
// list is what says so.
//
// Hand calculation, his 15 x 12 m plan (x 5 + 5 + 5, y 6 + 6, 250 mm wide):
//
// The concrete below the slab, not the whole depth: the slab over the beam is
// already in the panel the line carries.
//
//   X1, X3   450 mm: 25 x 0.25 x (0.450 - 0.140) = 1.9375 kN/m over 2 x 15 m
//   X2       500 mm: 25 x 0.25 x (0.500 - 0.140) = 2.25   kN/m over 15 m
//   Y1, Y4   600 mm: 25 x 0.25 x (0.600 - 0.140) = 2.875  kN/m over 2 x 12 m
//   Y2, Y3   650 mm: 25 x 0.25 x (0.650 - 0.140) = 3.1875 kN/m over 2 x 12 m
//
// The two Y lines were 650 and 700 before the panel shares were normalised.
// A panel's four edges now carry the panel and not 1.09 or 1.17 times it, the
// line loads fell 6.3 per cent with it, and both Y lines size one step
// shallower. The self weight follows the depth the design gives, which is what
// this file is about.
//
//   total = 2(1.9375 x 15) + 2.25 x 15 + 2(3.1875 x 12) + 2(3.5 x 12)
//         = 58.125 + 33.75 + 76.5 + 84 = 252.375 kN per floor.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/misc/frame_loads.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

const _hole = <(double, double)>[(4, 5), (6, 5), (6, 7), (4, 7)];

BuildingModel _model({
  List<BuildingOpening> openings = const [],
  bool grades = true,
}) {
  final project = Project(name: 'self weight');
  if (grades) {
    project.put(StorageKey.slabFcu, 30);
    project.put(StorageKey.slabFy, 400);
  }
  return BuildingModel.forTests(
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: 5,
    openings: openings,
    inputs: ProjectInputs(
      project: project,
      beamWidthMm: 250,
      columnLeastDimensionMm: 500,
    ),
  );
}

/// The hole from the third floor to the fifth: the line above it spans 10 m and
/// the one above that 12 m, which is what used to make every beam heavier.
const List<BuildingOpening> _holeFromFloor3 = <BuildingOpening>[
  BuildingOpening(id: 'O1', points: _hole, fromFloor: 3, toFloor: 5),
];

FrameLoadResult _loads(BuildingModel m) =>
    computeFrameLoads(m, FrameLoadInputs.ofLoads(m.loads)!);

/// The self weight per metre of the line whose plain name is [plain].
double _selfPerMetre(FrameLoadResult r, String plain) => r.lines
    .firstWhere((l) => l.name == '$plain-1' || l.name.startsWith('$plain@'))
    .selfWeightKnm;

void main() {
  group('a line with a design weighs its own section', () {
    final model = _model();
    final loads = _loads(model);

    test('each line, by hand', () {
      // ignore: avoid_print
      print('X1 ${_selfPerMetre(loads, 'X1').toStringAsFixed(4)} '
          'X2 ${_selfPerMetre(loads, 'X2').toStringAsFixed(4)} '
          'Y1 ${_selfPerMetre(loads, 'Y1').toStringAsFixed(4)} '
          'Y2 ${_selfPerMetre(loads, 'Y2').toStringAsFixed(4)} '
          'total ${loads.selfWeightKN.toStringAsFixed(3)}');
      // 0.25 x depth x 25, at the depth the design gave that line.
      expect(_selfPerMetre(loads, 'X1'), closeTo(1.9375, 1e-9));
      expect(_selfPerMetre(loads, 'X2'), closeTo(2.25, 1e-9));
      expect(_selfPerMetre(loads, 'Y1'), closeTo(2.875, 1e-9));
      expect(_selfPerMetre(loads, 'Y2'), closeTo(3.1875, 1e-9));
      // The old reading: every line at the deepest, 700 mm, slab included.
      expect(_selfPerMetre(loads, 'X1'), isNot(closeTo(4.375, 1e-9)));
    });

    test('the frame total is the sum of the seven lines, not seven of one', () {
      // X lines: 3 x 15 m, Y lines: 4 x 12 m.
      final hand =
          2 * 1.9375 * 15 + 2.25 * 15 + 2 * 2.875 * 12 + 2 * 3.1875 * 12;
      expect(loads.selfWeightKN, closeTo(hand, 1e-9));
      expect(loads.selfWeightKN, closeTo(237.375, 1e-9));
      // Seven at the deepest line would be 4.375 x 93 = 406.875, the number
      // this file exists to keep out.
      expect(loads.selfWeightKN, lessThan(4.375 * 93));
    });

    test('nothing is provisional when every line has a design', () {
      expect(loads.provisionalSelfWeightLines, isEmpty);
      expect(loads.selfWeightIsProvisional, isFalse);
    });
  });

  group('a 5 m line does not move when a 12 m line appears beside it', () {
    final full = _loads(_model());
    final banded = _loads(_model(openings: _holeFromFloor3));

    test('the short lines keep their own weight and their own depth', () {
      // X1 and X3 are 5 m bays in both buildings: same section, same weight.
      expect(_selfPerMetre(banded, 'X1'), closeTo(_selfPerMetre(full, 'X1'), 1e-9));
      expect(_selfPerMetre(banded, 'X3'), closeTo(_selfPerMetre(full, 'X3'), 1e-9));
      // X2 on floors 1-2 is the same three 5 m bays it was: it designs to 500
      // again, and weighs 3.125, not the 550 mm it reached while the 12 m span
      // above it was pulling every line's self weight up.
      final depths = _model(openings: _holeFromFloor3).beamDepthPerLine;
      expect(depths['X2@1-2'], 500.0);
      expect(_selfPerMetre(banded, 'X2@1-2'), closeTo(2.25, 1e-9));
    });

    test('the long line above the hole is the only one that got heavier', () {
      // Y2@3-5 is a single 12 m span: 950 mm when this file was written, so
      // 25 x 0.25 x 0.810 = 5.0625. The line now designs to 800 mm - L/15 for
      // the span, where 950 was L/12.6 - so the weight is 25 x 0.25 x 0.660 =
      // 4.125. The depth is the beam design's answer, not this file's: the
      // self weight is 25 x b x (h - slab) at whatever depth the design gives,
      // and that formula is what is being read here. What the guard is for is
      // the line above, which is unchanged and is why this number can move
      // without the file going quiet: the 5 m lines below keep their own
      // section (X1 and X3 at 450, X2@1-2 at 500) while the lines over the hole
      // deepen, which is the opposite of every line taking the deepest.
      expect(_selfPerMetre(banded, 'Y2@3-5'), closeTo(4.125, 1e-9));
      // Y2@1-2 is 650 mm: 25 x 0.25 x 0.510 = 3.1875. It was 700 mm before
      // the panel shares were normalised.
      expect(_selfPerMetre(banded, 'Y2@1-2'), closeTo(3.1875, 1e-9));
    });

    test('a wall is on the exterior line and not on the interior one', () {
      // X2@1-2 is the second X line, an interior line, and it used to read as
      // index 1 - the exterior line - because its index was parsed off the band
      // key. That put 11.024 kN/m of wall on an interior beam.
      final x2 = banded.lines.firstWhere((l) => l.name == 'X2@1-2-1');
      final x1 = banded.lines.firstWhere((l) => l.name == 'X1-1');
      expect(x2.wallKnm, 0);
      expect(x1.wallKnm, greaterThan(0));
    });
  });

  group('a line with no design yet weighs the provisional depth, and says so',
      () {
    final model = _model(grades: false);
    final loads = _loads(model);

    test('every line is named, and the weight is the provisional 700 net', () {
      expect(loads.provisionalSelfWeightLines, hasLength(7));
      expect(loads.provisionalSelfWeightLines, contains('X1'));
      expect(loads.provisionalSelfWeightLines, contains('Y2'));
      expect(loads.selfWeightIsProvisional, isTrue);
      for (final line in loads.lines) {
        expect(line.selfWeightIsProvisional, isTrue);
        expect(line.selfWeightKnm, closeTo(3.5, 1e-9));
      }
      expect(loads.selfWeightKN, closeTo(3.5 * 93, 1e-9));
    });

    test('a design turns the flag off line by line', () {
      // The same plan with its grades: no line is provisional any more, and
      // the weight is the section each line actually designs to.
      final designed = _loads(_model());
      expect(designed.provisionalSelfWeightLines, isEmpty);
      expect(designed.selfWeightKN, lessThan(loads.selfWeightKN));
    });
  });
}
