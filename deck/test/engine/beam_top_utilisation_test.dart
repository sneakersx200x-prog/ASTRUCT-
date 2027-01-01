// The top face's utilisation is on the row list the page and the tab share.
//
// It is the hogging moment over what the printed TOP bars carry at dT, on the
// web width (the flange is in tension over a support). The bottom face already
// had this row; the top face had none, so a section at 0.96 of its capacity
// read as a pass with nothing saying how near the edge it was.
import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/design/beam/beam_checks.dart';
import 'package:astruct/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every beam prints the utilisation of its printed top bars', () {
    final app = AppState();
    app.openProject(referenceProject());
    final reading = app.reading()!;
    final Map<String, double?> util = <String, double?>{};
    for (final b in reading.beams) {
      final name = b.line.lineName ?? b.line.name;
      final rows = beamRowsFor(b.design, name);
      final row = rows.where((c) => c.id == 'top-face-utilisation').toList();
      expect(row, hasLength(1), reason: '$name: no utilisation row');
      util[name] = row.single.value;
      // A ratio over 1.0 is a section whose printed steel does not carry the
      // moment it was designed for, and that must be a fail, not a pass.
      if (row.single.value != null) {
        expect(row.single.value! <= 1.0, isTrue, reason: '$name: ${row.single.value}');
      }
    }
    // Pinned, with the method beside each number so it can be recomputed from
    // the row: the hogging moment over what the printed TOP bars carry at dT on
    // the WEB width, fy 400, fcu 30.
    //
    // X1: muTop 84.99 kNm; top bars 6 phi 12 = 678.6 mm2 (the project's own
    // topBarMm is 12, and 651.3 mm2 rounds up to 6 bars); dT 409; b 250.
    // x = 678.6 x 347.83 / (13.4 x 250) = 70.4 mm
    // Mu = 13.4 x 250 x 70.4 x (409 - 35.2) / 1e6 = 88.2 kNm
    // 84.99 / 88.2 = 0.963 before the aggregate-silence fix; the 25 mm floor
    // moves the layout to 0.9738.
    expect(util['X1']!, closeTo(0.9738, 0.001));
    // Y2: muTop 201.36; top bars 10 phi 12 = 1131.0 (1054 rounds to 10);
    // dT 604.2; x = 1131.0 x 347.83 / 3350 = 117.4;
    // Mu = 13.4 x 250 x 117.4 x (604.2 - 58.7) / 1e6 = 214.5;
    // 201.36 / 214.5 = 0.938 before the fix; 0.9509 after it.
    expect(util['Y2']!, closeTo(0.9509, 0.001));
  });
}
