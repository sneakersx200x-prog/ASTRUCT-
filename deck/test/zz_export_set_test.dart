import 'package:astruct/plate_kernel/bridge/reference_building.dart' hide referenceProject;
// The set, exported from the tree rather than from the phone.
//
// The parent asked for the plates as files, not as a description of them: the
// export path lives inside the app, and a page that saves a PDF proves nothing
// about what is on it. This writes the sheets the bridge builds from the
// reference building into /downloads and prints what refused and why, so a
// missing sheet is named instead of quietly absent.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart' show referenceProject;
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/plate_kernel/bridge/bar_rows.dart';
import 'package:astruct/plate_kernel/bridge/model_rows.dart' show slabRowsFromModel, beamRowsForModel;
import 'package:astruct/plate_kernel/plate_kernel.dart' hide referenceProject;
import 'package:astruct/state/app_state.dart';

void main() {
  test('the sheets the bridge builds, written out', () async {
    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    final Project project = referenceProject();
    state.openProject(project);
    final model = state.model!;

    final List<String> refusals = <String>[];
    final List<BridgePlate> plates = <BridgePlate>[];

    for (final SlabRow row in slabRowsFromModel(model, refusals: refusals)) {
      plates.addAll(const PlateBridge().slabPlate(
        project: referenceProject().name,row: row, sheetNo: 'S-09B').plates);
    }
    final BridgeResult wall = const PlateBridge()
        .wallSheetFromProject(project: project, model: model, sheetNo: 'S-11');
    plates.addAll(wall.plates);
    refusals.addAll(wall.refusals);

    final BridgeResult beams = const PlateBridge().beamSheet(
        project: referenceProject().name,
      rows: beamRowsForModel(model),
      sheetNo: 'S-08',
    );
    plates.addAll(beams.plates);
    refusals.addAll(beams.refusals);

    final BridgeResult schedule = const PlateBridge().generalScheduleSheet(
        project: referenceProject().name,
      rows: barRowsForModel(model, project, refusals: refusals),
      sheetNo: 'S-12',
    );
    plates.addAll(schedule.plates);
    refusals.addAll(schedule.refusals);

    final Uint8List? face = File('assets/fonts/IBMPlexSansArabic-Regular.ttf').existsSync()
        ? File('assets/fonts/IBMPlexSansArabic-Regular.ttf').readAsBytesSync()
        : null;
    final ExportResult out = const PlateExporter().write(
      plates,
      fontTtf: face,
      fontName: 'NotoSansArabic',
    );
    // ignore: avoid_print
    print('SET plates=${plates.length} pdfs=${out.pdfs.length} dxfs=${out.dxfs.length} ok=${out.ok}');
    // ignore: avoid_print
    for (final String r in <String>[...refusals, ...out.refusals]) {
      print('REFUSED: $r');
    }
    Directory('/downloads').createSync(recursive: true);
    for (int i = 0; i < out.pdfs.length; i++) {
      File('/downloads/set-${i + 1}.pdf').writeAsBytesSync(out.pdfs[i]);
      // ignore: avoid_print
      print('WROTE /downloads/set-${i + 1}.pdf ${out.pdfs[i].length} bytes');
    }
    expect(out.pdfs, isNotEmpty, reason: 'no sheet came out at all');
  });
}
