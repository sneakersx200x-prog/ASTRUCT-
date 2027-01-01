// Three plates, three shapes of view, one rule: a view is measured at the
// scale its own builder put its numbers in.
//
// Measured on three builders at four denominators: the notes table rebuilds
// itself per scale and declares d; the stair ignores d and declares 20; the
// schedule ignores d and declares 1. In all three, extent and text scale
// together, so the declared denominator is the divisor for every one of them.
//
// Each of the three has already been green alone while another was broken -
// the notes plate refused at 182 x 46 mm on a 534 mm box, then the schedule
// refused at 1:200 when the notes plate was fixed - so all three live here.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/plate_kernel/plate_kernel.dart' hide referenceProject;
import 'package:astruct/state/app_state.dart';

Uint8List? _face() =>
    File('assets/fonts/IBMPlexSansArabic-Regular.ttf').existsSync()
        ? File('assets/fonts/IBMPlexSansArabic-Regular.ttf').readAsBytesSync()
        : null;

void main() {
  final AppState app = AppState(isAr: false, webFonts: false);
  app.openProject(referenceProject());
  tearDownAll(app.dispose);

  test('a notes plate places on A1, at any row count', () {
    for (final int rows in <int>[1, 10, 55]) {
      final BridgeResult r = const PlateBridge().notesSheet(
        sheetNo: 'S-01',
        project: referenceProject().name,
        notes: <String>[for (var i = 0; i < rows; i++) 'note $i: a line'],
      );
      final ExportResult out = const PlateExporter()
          .write(r.plates, fontTtf: _face(), fontName: 'NotoSansArabic');
      expect(out.ok, isTrue,
          reason: '$rows notes: ${out.refusals.join(' | ')}');
      // Main's call, 1 Jan: a notes plate places across as many sheets as its
      // rows need. One and ten rows are single sheets; 55 is the case the
      // paging exists for, and an assertion that it must be one PDF forbids
      // the machinery that is the right answer for 55 notes.
      expect(out.pdfs, isNotEmpty);
      expect(out.pdfs.length, r.plates.length);
    }
  });

  test('the bar schedule places', () {
    final BridgeResult r = const PlateBridge().generalScheduleSheet(
      project: referenceProject().name,
      rows: barRowsForModel(app.model!, app.project!, refusals: <String>[]),
      sheetNo: 'S-12',
    );
    final ExportResult out = const PlateExporter()
        .write(r.plates, fontTtf: _face(), fontName: 'NotoSansArabic');
    expect(out.ok, isTrue, reason: out.refusals.join(' | '));
  });

  test('the stair is refused on A4 and placed on A2 at 2.5 mm', () {
    final BridgePlate plate = const PlateBridge()
        .stairSheet(
            model: app.model!,
            project: app.project!,
            fcu: 30,
            fy: 420,
            sheetNo: 'S-10')
        .plates
        .first;
    final List<PlateView> views = plate.viewsAt!(5)!;

    final LayoutResult small = const LayoutEngine().compose(
      views: views,
      paper: const Paper(size: PaperSize.a4),
      block: plate.block,
      notes: plate.notes,
      viewsAt: plate.viewsAt,
    );
    expect(small.ok, isFalse,
        reason: 'the stair fits A4, so this test is measuring nothing');
    expect(small.refusals.first, contains('2.5 mm'),
        reason: 'the refusal names the floor it could not hold');

    final LayoutResult big = const LayoutEngine().compose(
      views: views,
      paper: const Paper(size: PaperSize.a2),
      block: plate.block,
      notes: plate.notes,
      viewsAt: plate.viewsAt,
    );
    expect(big.ok, isTrue, reason: big.refusals.join(' | '));
    expect(big.sheets.first.smallestPrintedTextMm, greaterThanOrEqualTo(2.5),
        reason: 'the sheet is placed, and its words print at the floor');
  });
}
