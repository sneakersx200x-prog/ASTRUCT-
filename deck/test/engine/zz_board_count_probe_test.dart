// The board's own count, on the reference building: every check the open
// project's designs produced, and how many of them pass.
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';

Project _project() => Project(
  name: 'b501q',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5, 5],
      'ySpans': <double>[4, 4, 4],
      'floors': 5.0,
      'storeyHeights': <double>[3.5, 3, 3, 3, 3],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
    },
    'loads': <String, dynamic>{
      'gConc': 25.0, 'finishes': 1.995, 'plaster': 0.4, 'partitions': 1.0,
      'extra': 0.0, 'roofFinishes': 2.0, 'live': 2.0, 'roofLive': 2.0,
    },
    'slab': <String, dynamic>{'fcu': 30.0, 'fy': 400.0},
    'column': <String, dynamic>{'ke': 1.0},
    'cover': <String, dynamic>{'slab': 25.0, 'beam': 30.0, 'column': 40.0},
  },
);

void main() {
  test('the board count', () {
    final AppState s = AppState(webFonts: false)..openProject(_project());
    addTearDown(s.dispose);
    final rows = s.checkRows();
    final byVerdict = <String, int>{};
    for (final r in rows) {
      final v = r.check.verdict;
      byVerdict.update(v.name, (int v) => v + 1, ifAbsent: () => 1);
    }
    // ignore: avoid_print
    print('BOARD rows=${rows.length} byVerdict=$byVerdict');
    expect(rows, isNotEmpty);
  });
}
