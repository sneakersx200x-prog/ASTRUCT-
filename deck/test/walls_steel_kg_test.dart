// What the seismic minimum costs on a wall, in kilos.
//
// The wall is the one the golden draws: 4.0 m long, 3.0 m high, 200 mm thick -
// twelve square metres a face. It is designed twice, with cl 6-8-1 stating it as
// part of the seismic-resisting system and without, and the two schedules are
// weighed. The numbers are here so the next person to move the minimum sees what
// it costs, and the reasons are here so they see why it moved where it did:
//
//   the vertical bars do not change - 6-5 (0.5 per cent of A_creq, Table 6-14)
//   governs them in both runs, and the seismic floor of 0.25 per cent is below
//   what 6-5 already asks for on this wall;
//   the horizontal bars stay the 8 mm the project states - the engine does not
//   raise a stated bar to the 10 mm floor of 6-8-3-3-2 (ب) p.6-91, because a
//   bar the engineer wrote as 8 and the drawing shows as 10 is a number nobody
//   can account for. The row is a check, and on the seismic wall it fails;
//   the ends appear - 6-8-3-3-3 (ب) puts 0.2 per cent of Ac at each end, in
//   12 mm bars or larger, and 6-5 asks for no concentrated steel at all.
//
// A number without its reason breaks the first time someone edits the engine and
// nobody can tell whether the change was the point or the damage.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/model/model_from_project.dart';
import 'package:astruct/engine/design/schedule/bar_schedules.dart';
import 'package:astruct/engine/input/tools/bar_schedule.dart'
    show BarScheduleRow, ElementSchedule;
import 'package:astruct/engine/design/walls/wall_engine.dart';
import 'package:astruct/engine/design/walls/walls_inputs_of.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/plate_kernel/bridge/wall_rows.dart';
import 'package:astruct/engine/design/walls/walls_for_model.dart';

/// The golden's wall, with every input the engine asks for: a card that is
/// complete, so the only variable between the two runs is cl 6-8-1.
Project _project({required bool seismic}) {
  final Project p = Project(name: 'wall');
  p.modules['slab'] = <String, dynamic>{'fcu': 35.0, 'fy': 400.0};
  p.modules['model'] = <String, dynamic>{
    'xSpans': <double>[4.0, 4.0, 4.0],
    'ySpans': <double>[4.0, 4.0],
    'storeyHeights': <double>[3.0],
    'floors': 1.0,
    'columnSideM': 0.4,
    'beamWidthM': 0.25,
    'slabThicknessM': 0.14,
  };
  // The two keys the wall's cover is read through. `wallsInputsOf` reads the
  // cover as the project's `cover/column` raised to جدول (٤-١٣) through the
  // project's exposure section, and this fixture entered neither - so the four
  // measurements below never ran and the numbers in them were never checked
  // against the engine.
  p.modules['cover'] = <String, dynamic>{
    'column': 25.0,
    'crackSection': 'first',
  };
  p.modules['walls'] = <String, dynamic>{
    'rows': <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'W1',
        'x0': 0.0,
        'y0': 0.0,
        'x1': 4.0,
        'y1': 0.0,
        't': 200.0,
        'h': 3000.0,
        'level': 0,
      },
    ],
    'ka': 0.8,
    'cbd': 0.85,
    // dc became a required input at 0ea51e41a - the column's bar,
    // which the walls are designed against. This fixture predates
    // it, so the engine refused the wall by name and the four
    // measurements below never ran. 16 mm is the bar the other
    // walls fixtures use. No asserted number changed.
    'dc': 16.0,
    'verticalBarMm': 12.0,
    'verticalSpacingMm': 200.0,
    // The bar 6-5-2-2 allows and 6-8-3-3-2 (ب) refuses on a seismic wall: the
    // two tests below are about that difference, so the fixture states 8.
    'horizontalBarMm': 8.0,
    'horizontalSpacingMm': 200.0,
    'rhoPct': 0.25,
    'design': <String, dynamic>{
      'W1': <String, dynamic>{
        'lf': 2860.0,
        'k': 1.0,
        'support': 1.0,
        'bracing': 1.0,
      },
    },
    'loads': <String, dynamic>{
      'W1': <String, dynamic>{
        'qU': 300.0,
        'pu': 200.0,
        'm2': 150.0,
        'm1': 150.0,
        'seismic': seismic,
      },
    },
  };
  return p;
}

WallDesign _design(Project p) {
  final BuildingModel m = modelFor3D(p)!;
  final Map<String, dynamic> one =
      (((p.modules['walls']!['loads'] as Map)['W1']) as Map)
          .cast<String, dynamic>();
  double? at(String k) => (one[k] as num?)?.toDouble();
  final List<WallNode> walls = <WallNode>[
    for (final WallNode w in m.walls!)
      w.withLoads(
        qUKn: at('qU'),
        puKn: at('pu'),
        m2Knm: at('m2'),
        m1Knm: at('m1'),
        seismicWall: one['seismic'] as bool?,
      ),
  ];
  final List<String> refusals = <String>[];
  final List<WallDesign> ds = wallDesignsForModel(
    walls: walls,
    inputs: wallsInputsOf(p, m),
    refusals: refusals,
  );
  // The guard before every number below. A refused wall has no schedule, and
  // the four measurements in this file then assert nothing at all - which is
  // how they stayed red for an hour reading "Expected: empty / Actual: [...dc
  // is not entered...]" inside a test about bar diameters.
  expect(
    refusals,
    isEmpty,
    reason: 'the wall was refused: ${refusals.join(' · ')}',
  );
  return ds.single;
}

/// The schedule's own rows, weighed: a bar is its section times its cut length,
/// and steel is 7.85 g a cubic centimetre.
double _kg(WallDesign d) {
  double kg = 0;
  for (final BarScheduleRow r in wallElementSchedule(d, fcu: 30, fy: 400).rows) {
    kg += r.count *
        (r.cutMm / 1000.0) *
        (math.pi * r.diameterMm * r.diameterMm / 4.0) *
        7.85e-3;
  }
  return kg;
}

/// One schedule row, by its role.
BarScheduleRow _row(WallDesign d, String role) => wallElementSchedule(d, fcu: 30, fy: 400)
    .rows
    .firstWhere((BarScheduleRow r) => r.role == role);

void main() {
  // The wall's two faces: 4.0 m by 3.0 m.
  const double faceM2 = 12.0;

  test('the seismic wall weighs 306.27 kg, and the section is refused', () {
    final WallDesign withSeismic = _design(_project(seismic: true));
    final WallDesign without = _design(_project(seismic: false));

    // Measured on the engine at this fixture: a 4.0 x 3.0 m face, 200 mm
    // thick, 12 mm vertical at 200 both faces, 8 mm horizontal at 200.
    final double after = _kg(withSeismic);
    final double before = _kg(without);
    expect(after, closeTo(306.27, 0.01));
    expect(before, closeTo(206.92, 0.01));
    // Per square metre of face, which is the number that travels to a building.
    expect(after / faceM2, closeTo(25.52, 0.01));
    expect(before / faceM2, closeTo(17.24, 0.01));
    // A weight on a section the clause refuses is a weight, not a design. The
    // verdict travels with it so a schedule with 306.27 in it cannot be read
    // as a wall somebody checked.
    expect(
      withSeismic.checks
          .firstWhere((Check c) => c.id == 'seismic_horizontal_bar')
          .verdict,
      CheckVerdict.fail,
    );
  });

  test('the vertical bars are the same in both runs, and 6-5 is why', () {
    final WallDesign withSeismic = _design(_project(seismic: true));
    final WallDesign without = _design(_project(seismic: false));
    final BarScheduleRow a = _row(withSeismic, 'vertical, each face');
    final BarScheduleRow b = _row(without, 'vertical, each face');
    expect(a.diameterMm, b.diameterMm);
    expect(a.count, b.count);
    // 6-5-2-2-1 and Table 6-14 set the total vertical steel on A_creq, and on
    // this wall that floor is already above the seismic 0.25 per cent: the
    // row's own limit is the same in both runs.
    double? limitOf(WallDesign d) => d.checks
        .firstWhere((Check c) => c.id == 'steel_min')
        .limit;
    expect(limitOf(withSeismic), isNotNull);
    expect(limitOf(withSeismic), limitOf(without));
  });

  test('the horizontal bar stays the 8 mm the project states, and the seismic '
      'floor refuses it rather than lifting it', () {
    final WallDesign withSeismic = _design(_project(seismic: true));
    final WallDesign without = _design(_project(seismic: false));
    expect(_row(without, 'horizontal, each face').diameterMm, 8.0);
    // Not 10: the engine does not substitute a bar into a section the engineer
    // stated. It states the shortfall instead, and the wall keeps the bar it
    // was drawn with until he raises it.
    expect(_row(withSeismic, 'horizontal, each face').diameterMm, 8.0);
    Check checkOf(WallDesign d) => d.checks.firstWhere(
        (Check c) => c.id == 'seismic_horizontal_bar');
    // Outside the seismic system 6-5-2-2 allows 8 mm and 6-8-3-3-2 (ب) is not
    // the wall's clause at all: the row is not applicable, not a pass.
    expect(checkOf(without).verdict, CheckVerdict.notApplicable);
    expect(checkOf(withSeismic).verdict, CheckVerdict.fail);
  });

  test('the ends appear, fifteen 12 mm bars a side', () {
    final WallDesign withSeismic = _design(_project(seismic: true));
    final WallDesign without = _design(_project(seismic: false));
    expect(
      wallElementSchedule(without, fcu: 30, fy: 400)
          .rows
          .where((BarScheduleRow r) => r.role.contains('concentrated')),
      isEmpty,
      reason: '6-5 asks for no concentrated steel, so a wall outside the '
          'seismic system carries none',
    );
    final BarScheduleRow ends = _row(withSeismic, 'concentrated, both ends');
    expect(ends.diameterMm, 12.0);
    // Thirty bars in the wall, fifteen at each end, and the row says both ends
    // because that is what it counts.
    expect(ends.count, 30);
    expect(withSeismic.endBarCountPerEnd, 15);
  });
}
