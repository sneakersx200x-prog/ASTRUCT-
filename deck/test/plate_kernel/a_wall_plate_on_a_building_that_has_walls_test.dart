// The wall plate, on a building that has walls.
//
// The reference project holds no wall at all - not an unplaced row, no walls
// module - so the wall plate refuses on it with "the model holds no wall" and
// the set ships without a wall sheet. This fixture is that building plus walls,
// and nothing else about it changes: adding walls to referenceProject() would
// move every number every other test measures, so the walls live here.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/plate_kernel/bridge/reference_building.dart';
import 'package:astruct/plate_kernel/plate_kernel.dart';
import 'package:astruct/state/app_state.dart';

Project _projectWithWalls() {
  final Project base = referenceProject();
  final Project p = Project(
    name: base.name,
    modules: <String, Map<String, dynamic>>{
      for (final MapEntry<String, Map<String, dynamic>> e in base.modules.entries)
        e.key: Map<String, dynamic>.of(e.value),
    },
  );
  p.modules['walls'] = <String, dynamic>{
    // The seven numbers the wall engine asks for, before it will compute a
    // wall: the two soil factors, the two faces of steel, and the ratio.
    'ka': 0.33,
    'cbd': 1.0,
    'verticalBarMm': 12,
    'verticalSpacingMm': 200,
    'horizontalBarMm': 10,
    'horizontalSpacingMm': 200,
    'rhoPct': 0.25,
    'dc': 16,
    'rows': <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'W1', 'x0': 0.0, 'y0': 0.0, 'x1': 6.0, 'y1': 0.0,
        't': 200.0, 'h': 3000.0, 'level': 0,
      },
      <String, dynamic>{
        'id': 'W2', 'x0': 6.0, 'y0': 0.0, 'x1': 6.0, 'y1': 5.0,
        't': 200.0, 'h': 3000.0, 'level': 0,
      },
    ],
    'loads': <String, dynamic>{
      'W1': <String, dynamic>{'qU': 40.0, 'pu': 500.0, 'm2': 30.0, 'm1': 10.0},
      'W2': <String, dynamic>{'qU': 35.0, 'pu': 420.0, 'm2': 24.0, 'm1': 8.0},
    },
  };
  return p;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the wall plate builds on a building that holds walls', () {
    final Project p = _projectWithWalls();
    final AppState st = AppState(isAr: false, webFonts: false);
    st.openProject(p);
    expect(st.model, isNotNull, reason: 'the fixture opens no model');
    // ignore: avoid_print
    print('WALLS IN THE MODEL ${st.model!.walls?.length}');
    expect(st.model!.walls, isNotNull,
        reason: 'the model must carry the walls the project holds, or the plate '
            'refuses for a reason that is not the building');
    expect(st.model!.walls!.length, 2);

    final BridgeResult built = const PlateBridge()
        .wallSheetFromProject(project: p, model: st.model!, sheetNo: 'S-11');
    // ignore: avoid_print
    print('WALL PLATE plates=${built.plates.length} refusals=${built.refusals}');
    expect(built.plates, isNotEmpty,
        reason: 'a building with two walls has a wall plate: '
            '${built.refusals.join("; ")}');
    final ExportResult out = const PlateExporter().write(built.plates);
    // ignore: avoid_print
    print('WALL SET ok=${out.ok} sheets=${out.sheets.length} '
        'paper=${out.sheets.map((s) => s.paper.size.code).toList()} '
        'fill=${out.sheets.map((s) => (s.fillRatio * 100).toStringAsFixed(0)).toList()} '
        'text=${out.sheets.map((s) => s.smallestPrintedTextMm.toStringAsFixed(2)).toList()}');
    expect(out.ok, isTrue, reason: out.refusals.join('; '));
    for (final SheetLayout s in out.sheets) {
      expect(s.smallestPrintedTextMm, greaterThanOrEqualTo(2.0));
    }
  }, timeout: const Timeout(Duration(minutes: 6)));
}
