// The building the census photographs: one grid, and the same grid with a wall.
//
// Sixty-one images were drawn on a project with no wall in it. The wall page
// printed «the model holds no wall yet» in every one of them, so the census
// covered a screen nobody runs, and the screens a wall reaches - the wall page,
// the plan, the 3D, the checks, the bill and the plates - had no picture at all.
//
// So the census draws two fixtures in one run: this building, and this building
// with one wall. The second is the first with a row added, not a second project
// written out beside it, so a difference between their pictures is the wall and
// nothing else - the grid, the loads and the clock are the same in both.
//
// The wall is designed, not refused. Five tests were red once because a wall
// fixture had entered no `dc`: the engine refused the wall at its card, the
// schedule came back empty, and the assertions about bars measured nothing at
// all. So every input the wall engine reads is entered here - the bar it is
// detailed to, the cover coefficients, the bars and their spacing, the steel
// ratio, the four choices the code cannot make, and the loads - and the census
// asserts the design ran before it photographs the page.
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/model/model_from_project.dart';
import 'package:astruct/engine/design/walls/wall_engine.dart';
import 'package:astruct/engine/design/walls/walls_inputs_of.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/plate_kernel/bridge/wall_rows.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/engine/design/walls/walls_for_model.dart';

/// The numbers the slab and the loads have carried since the first census, so
/// the building with a wall is the building the older images were drawn on.
const Map<String, double> _slab = <String, double>{
  'fcu': 30,
  'fy': 420,
  'cover': 25,
  'barDia': 12,
  'thickness': 140,
  'spanM': 5,
  'otherSpanM': 6,
  'wu': 12.5,
  'shortContinuity': 0,
  'longContinuity': 0,
  'wDead': 9.0,
  'wLive': 2.0,
};

const Map<String, double> _loads = <String, double>{
  'gConc': 25,
  'finishes': 1.5,
  'plaster': 0.5,
  'partitions': 1.0,
  'extra': 0.5,
  'roofFinishes': 1.5,
  'live': 2.0,
  'roofLive': 1.5,
};

/// Creates the census project in [state], with a wall when [withWall].
///
/// The building is the one the census has always drawn: 5.0 x 5.0 x 5.0 m by
/// 6.0 x 6.0 m, five storeys at 3.10 m, 500 mm columns, 250 mm beams and a
/// 140 mm slab. The wall, when asked for, is [censusWall].
/// [withCover] enters the two keys the walls' cover is read through, and it is
/// a separate project on purpose: a census whose building carries every input
/// measures nothing. The building without them is the one that says what the
/// page refuses for, and the difference between the two is what the wall module
/// costs.
Future<Project> censusProject(
  AppState state, {
  required ProjectStore store,
  required bool withWall,
  bool withCover = false,
}) async {
  final (Project p, _) = await state.createProject(
    'مبنى سكني نموذجي',
    xSpans: <double>[5, 5, 5],
    ySpans: <double>[6, 6],
    floors: 5,
    storeyHeightM: 3.1,
    columnSideM: 0.5,
    beamWidthM: 0.25,
    slabThicknessM: 0.14,
  );
  for (final MapEntry<String, double> v in _slab.entries) {
    p.setValue('slab', v.key, v.value);
  }
  for (final MapEntry<String, double> v in _loads.entries) {
    p.setValue('loads', v.key, v.value);
  }
  if (withCover) {
    // The cover the design reads and the table it is raised through. `_slab`'s
    // 25 mm is the calculator's cover row, not the building's: `wallsInputsOf`
    // reads `cover/column`, and a project with only the calculator's number is
    // a project that has not answered.
    //
    // 30 mm here, where the app's own creation path writes 25 for this exposure
    // section. That difference is deliberate and stays: the census measures the
    // building it has always drawn, and moving its cover to 25 changes what it
    // measures. `cover/column` is a live key - `app_state.dart` writes it from
    // `coverReadiness` and the walls and the frame read it - so this is not one
    // of the dead soil keys and there is nothing here to fix.
    p.setValue('cover', 'column', 30.0);
    p.setValue('cover', 'crackSection', 'second');
  }
  if (withWall) p.modules['walls'] = censusWall();
  await store.save(p);
  return p;
}

/// One wall on the census building, with every input the engine reads.
///
/// A row the plan would write: along the first grid line, 5.0 m long, 200 mm
/// thick, the clear height of one storey - 3.10 m less the 140 mm slab, so
/// 2960 mm between the slabs it is cast against. Level 0, the ground floor.
///
/// The card beside it is complete, and each number is the one the wall page's
/// own fixture carries: the bar the wall is detailed to (16 mm), k_a and cb_d,
/// 12 mm bars at 200 mm both ways, 0.25 % of steel, the clear distance and the
/// three choices the code does not make for the engineer, and the loads - a
/// 300 kN shear the wall passes, the axial load and the moments beside it. A
/// wall without any of these is refused by name, and a refused wall is a page
/// of refusals photographed as if it were the page.
Map<String, dynamic> censusWall() => <String, dynamic>{
      'rows': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'W1',
          'x0': 0.0,
          'y0': 0.0,
          'x1': 5.0,
          'y1': 0.0,
          't': 200.0,
          'h': 3100.0,
          'level': 0,
        },
      ],
      'dc': 16.0,
      'ka': 0.8,
      'cbd': 0.85,
      'verticalBarMm': 12.0,
      'verticalSpacingMm': 200.0,
      'horizontalBarMm': 12.0,
      'horizontalSpacingMm': 200.0,
      'rhoPct': 0.25,
      'design': <String, dynamic>{
        'W1': <String, dynamic>{
          'lf': 2960.0,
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
          'seismic': true,
        },
      },
    };

/// What stops the census building's wall from being designed, if anything.
///
/// The same call the wall page makes, from the same inputs, so the census is
/// asking the question the screen asks. Empty means the wall was designed: the
/// page is a page of numbers, and the picture of it is a picture of the wall.
List<String> censusWallRefusals(Project p) {
  final BuildingModel? model = modelFor3D(p);
  final List<String> refusals = <String>[];
  final List<WallDesign> designs = wallDesignsForModel(
    walls: model?.walls ?? const <WallNode>[],
    inputs: wallsInputsOf(p, model),
    refusals: refusals,
    project: p,
  );
  return <String>[
    ...refusals,
    if (designs.isEmpty) 'no wall design came back',
  ];
}
