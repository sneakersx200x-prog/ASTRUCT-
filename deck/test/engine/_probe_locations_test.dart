import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_store.dart';
import '../fixtures/cover_fixture.dart';

void main() {
  test('probe locations', () {
    final AppState s = AppState(webFonts: false);
    s.openProject(Project(
      name: 'p',
      modules: <String, Map<String, dynamic>>{
        'model': <String, dynamic>{
          'xSpans': <double>[5, 5],
          'ySpans': <double>[6, 6],
          'floors': 2,
          'storeyHeights': <double>[3.0, 3.0],
          'columnSideM': 0.5,
          'beamWidthM': 0.25,
          'slabThicknessM': 0.14,
        },
        'loads': <String, dynamic>{
          'gConc': 25.0,
          'finishes': 1.995,
          'plaster': 0.4,
          'partitions': 1.0,
          'extra': 0.0,
          'roofFinishes': 2.0,
          'live': 2.0,
          'roofLive': 2.0,
        },
        'slab': <String, dynamic>{'fcu': 30, 'fy': 420},
      },
    ));
    final m = s.model!;
    final d = modelColumnDesign(m, const [], const ColumnsConfig(
    brace: BraceState.unbraced,coverMm: testCoverMm, fcu: 30, fy: 420));
    final l = d.locations.first;
    // ignore: avoid_print
    print('locations ${d.locations.length} groups ${d.groups.length} | '
        'C${l.id} reaction ${l.reactionKN} mx ${l.mxKNm} my ${l.myKNm}');
    // ignore: avoid_print
    print('model loads: ${m.loads}');
  });
}
