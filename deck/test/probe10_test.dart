import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/loads/occupancy.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';

void main() {
  test('probe10', () async {
    for (final bool a in <bool>[true, false]) {
      for (final bool r in <bool>[true, false]) {
        for (final RoofSlope s in RoofSlope.values) {
          final RoofAnswers ans = RoofAnswers(accessible: a, rigid: r, slope: s);
          print('ROOF a=$a r=$r ${s.name} row=${ans.row?.id} live=${ans.liveKnm2}');
        }
      }
    }
    final Directory dir = Directory.systemTemp.createTempSync('p10');
    final ProjectStore store = ProjectStore(files: IoProjectFiles(dir));
    final AppState app = AppState(isAr: true, webFonts: false, store: store);
    await app.createProject('Villa',
        xSpans: <double>[5, 5, 5], ySpans: <double>[6, 6], floors: 3,
        storeyHeightM: 3.1, columnSideM: 0.5, beamWidthM: 0.25,
        slabThicknessM: 0.14, fcuMpa: 30, fyMpa: 420, exposureSection: 'second',
        occupancy: Occupancy.office, finishesKnm2: 1.5, plasterKnm2: 0.4,
        partitionsKnm2: 1.0, extraDeadKnm2: 0, roofFinishesKnm2: 2.0,
        gConcKnm3: 25,
        roof: const RoofAnswers(
            accessible: false, rigid: true, slope: RoofSlope.flat));
    print('P10 loads=${app.loadGaps} roofLive=${app.project?.maybeNumber('loads', 'roofLive')}');
    final Map<String, int> v = <String, int>{};
    for (final dynamic r in app.checkRows()) {
      v[(r.check as Check).verdict.name] = (v[(r.check as Check).verdict.name] ?? 0) + 1;
    }
    print('P10 rows=${app.checkRows().length} $v');
    app.dispose();
  });
}
