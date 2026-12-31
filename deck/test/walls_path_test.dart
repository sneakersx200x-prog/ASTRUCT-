// The wall's whole path, in one test: the card the engineer fills, the design
// the engine makes of it, the checks it ran, the schedule it cuts, and the plate
// that goes on the sheet.
//
// Every piece of this was tested on its own and nothing tested that they are the
// same wall. A chain can be sound link by link and still be broken at a joint:
// a field the screen writes and the bridge never reads, a schedule cut from a
// design the plate was not handed, a plate drawn from numbers nobody entered.
// So this test walks the path the app walks - modelFor3D, withLoads,
// wallsInputsOf, wallDesignsForModel, wallElementSchedule, WallPlate - and
// prints the numbers it meets, because a path that passes and prints nothing is
// a path nobody can check by eye.
//
// One thing the numbers say out loud: this wall takes no lateral force. It is
// not a member of the frame - the frame agent's work - so its Q_u is the number
// typed on the card and not a share of the storey shear. That is an open item,
// not a property of this test.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/model/model_from_project.dart';
import 'package:astruct/engine/design/schedule/bar_schedules.dart';
import 'package:astruct/engine/design/walls/wall_engine.dart';
import 'package:astruct/engine/design/walls/walls_inputs_of.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/tools/bar_schedule.dart'
    show BarScheduleRow;
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/plate_kernel/bridge/wall_rows.dart';
import 'package:astruct/plate_kernel/src/generators/wall_plate.dart';
import 'package:astruct/engine/design/walls/walls_for_model.dart';

/// The project as the card leaves it: one 4.0 x 3.0 m wall, 200 mm thick, every
/// input the engine asks for entered, and a second wall dying into it so the
/// intersection row has something to read.
Project _project() {
  final Project p = Project(name: 'مسار');
  p.modules['slab'] = <String, dynamic>{'fcu': 35.0, 'fy': 400.0};
  // The cover the walls design reads, and the exposure section it is raised
  // against: without both, designCoverOrNull answers null and the page refuses
  // every wall with 'cover is not entered'.
  p.modules['cover'] = <String, dynamic>{'column': 25.0, 'crackSection': 'first'};
  p.modules['model'] = <String, dynamic>{
    'xSpans': <double>[4.0, 4.0, 4.0],
    'ySpans': <double>[4.0, 4.0],
    'storeyHeights': <double>[3.0],
    'floors': 1.0,
    'columnSideM': 0.4,
    'beamWidthM': 0.25,
    'slabThicknessM': 0.14,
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
      // W2's end lands on W1's span: a tee, which is the joint cl 6-8-3-3-3 (أ)
      // names and the paper does not size.
      <String, dynamic>{
        'id': 'W2',
        'x0': 2.0,
        'y0': 0.0,
        'x1': 2.0,
        'y1': 3.0,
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
    'horizontalBarMm': 12.0,
    'horizontalSpacingMm': 200.0,
    'rhoPct': 0.25,
    'design': <String, dynamic>{
      for (final String id in <String>['W1', 'W2'])
        id: <String, dynamic>{
          'lf': 2860.0,
          'k': 1.0,
          'support': 1.0,
          'bracing': 1.0,
        },
    },
    'loads': <String, dynamic>{
      for (final String id in <String>['W1', 'W2'])
        id: <String, dynamic>{
          'qU': 300.0,
          'pu': 200.0,
          'm2': 150.0,
          'm1': 150.0,
          'seismic': true,
        },
    },
  };
  return p;
}

/// The design the app draws, built the way the app builds it.
List<WallDesign> _designs(Project p) {
  final BuildingModel m = modelFor3D(p)!;
  final Map<String, dynamic> loads =
      (p.modules['walls']!['loads'] as Map).cast<String, dynamic>();
  final List<WallNode> walls = <WallNode>[
    for (final WallNode w in m.walls!)
      () {
        final Map<String, dynamic> one =
            (loads[w.id] as Map).cast<String, dynamic>();
        double? at(String k) => (one[k] as num?)?.toDouble();
        return w.withLoads(
          qUKn: at('qU'),
          puKn: at('pu'),
          m2Knm: at('m2'),
          m1Knm: at('m1'),
          seismicWall: one['seismic'] as bool?,
        );
      }(),
  ];
  final List<String> refusals = <String>[];
  final List<WallDesign> ds = wallDesignsForModel(
    walls: walls,
    inputs: wallsInputsOf(p, m),
    refusals: refusals,
  );
  expect(refusals, isEmpty, reason: 'the model refuses nothing with a full card');
  return ds;
}

double _kg(List<BarScheduleRow> rows) {
  double kg = 0;
  for (final BarScheduleRow r in rows) {
    kg += r.count *
        (r.cutMm / 1000.0) *
        (math.pi * r.diameterMm * r.diameterMm / 4.0) *
        7.85e-3;
  }
  return kg;
}

void main() {
  test('a wall goes from the card to the plate as one wall', () {
    final List<WallDesign> ds = _designs(_project());
    expect(ds, hasLength(2));

    double totalKg = 0;
    for (final WallDesign d in ds) {
      final List<BarScheduleRow> rows = wallElementSchedule(d, fcu: 30, fy: 400).rows;
      totalKg += _kg(rows);

      // 1. the input the card wrote arrived, and it is the card's number.
      expect(d.input.qU, 300);
      expect(d.input.puKn, 200);
      expect(d.input.m2Knm, 150);
      expect(d.input.m1Knm, 150);
      expect(d.input.seismicWall, isTrue);
      expect(d.input.lf, 2860);

      // 2. the design ran: a steel area, a bar, a spacing.
      expect(d.input.t, 200);
      // The plan's own line: W1 runs 4.0 m, W2 3.0 m. A design that reads the
      // wrong length designs the wrong wall.
      expect(d.input.length, d.input.id == 'W1' ? 4000 : 3000);
      expect(d.input.height, 3000);
      expect(rows, isNotEmpty, reason: '${d.input.id} has a schedule');

      // 3. every row the seismic clauses ask for is on the list, with a verdict.
      final Set<String> ids = <String>{
        for (final Check c in d.checks) c.id,
      };
      expect(ids, containsAll(<String>[
        'slenderness',
        'axial_6_56',
        'steel_min',
        'shear_65',
        // 6-8-3-3-1's floor used to be a row on every wall, named
        // `seismic_vertical`. It is a row only when it decides, and it rides as
        // a sentence inside `steel_min` when 6-5 is above it - so the row that
        // is always there is `seismic_vertical_bar`, and this test asks for
        // that one. Asking for the conditional row made a wall that had passed
        // read as a wall missing a check.
        'seismic_vertical_bar',
        'seismic_horizontal_bar',
        'seismic_ties',
        'seismic_concentrated',
        'seismic_intersections',
      ]));
      // 4. the plate is drawn from the same wall: it carries the mark and the
      // shear state the design reached.
      final WallPlate plate = WallPlate(
        input: WallPlateInput(
          mark: d.input.id,
          lengthMm: d.input.length!,
          heightMm: d.input.height!,
          thicknessMm: d.input.t!,
          coverMm: d.coverMm,
          meshes: const <WallMesh>[],
          shearNote: d.checks
              .firstWhere((Check c) => c.id == 'shear_65')
              .noteEn,
        ),
      );
      final List<String> notes =
          plate.views().expand((dynamic v) => (v.notes as List<dynamic>).cast<String>()).toList();
      expect(plate.views(), isNotEmpty);

      // ignore: avoid_print
      print('PATH ${d.input.id}: verdict=${d.verdict.name} '
          'rows=${rows.length} kg=${_kg(rows).toStringAsFixed(1)} '
          'ends=${d.endBarCountPerEnd}@${d.endBarDiaMm}mm '
          'plateNotes=${notes.length}');
      for (final BarScheduleRow r in rows) {
        // ignore: avoid_print
        print('   ${r.mark} ${r.role}: '
            '${r.count} x d${r.diameterMm.toStringAsFixed(0)} '
            'cut ${r.cutMm.toStringAsFixed(0)}');
      }
    }
    // ignore: avoid_print
    print('PATH total: ${totalKg.toStringAsFixed(1)} kg for two walls');

    // The tee is read from the plan, and the wall that carries it is a question
    // rather than a pass.
    final WallDesign w2 = ds.firstWhere((WallDesign d) => d.input.id == 'W2');
    final Check hit = w2.checks.firstWhere(
      (Check c) => c.id == 'seismic_intersections',
    );
    expect(hit.verdict, CheckVerdict.review);
    expect(hit.noteEn, contains('W1'));
    // The wall is not a pass, and the row that decides it is the spacing of the
    // bars the engineer entered: phi 12 at 200 mm against the 180 mm ceiling
    // (15 x 12), 6-5-2-2-2 p.6-62. This read `review` until the row's note was
    // rebuilt from the bars the verdict measures: the note used to print the
    // engine's own choice, T10@150, which sits on its ceiling and passes, so a
    // row about other bars wore the word OK under a verdict of FAIL.
    final Check horizontalSpacing = w2.checks.firstWhere(
      (Check c) => c.id == 'horizontal_bar_spacing',
    );
    expect(horizontalSpacing.verdict, CheckVerdict.fail);
    expect(horizontalSpacing.noteEn, startsWith('FAIL'));
    expect(horizontalSpacing.noteEn, contains('T12@200'));
    expect(horizontalSpacing.noteEn, contains('200 <= 180'));
    expect(w2.verdict, CheckVerdict.fail);
  });
}
