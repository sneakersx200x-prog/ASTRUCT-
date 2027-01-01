// The notes sheet's column is the sheet it prints on, not A1 whatever is asked.
//
// Read from A1 always, the table was 783 mm wide and a notes plate could be
// nothing but an A1: A2, A3 and A4 were refused on width, not on height, and the
// refusal printed a size that read as a fit. The column now comes from the paper
// the plate is built for, and A1 - the register's paper - is byte for byte what
// it was.
import 'dart:io';
import 'dart:typed_data';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/plate_kernel/plate_kernel.dart' hide referenceProject;
import 'package:astruct/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List? _face() => File('assets/fonts/IBMPlexSansArabic-Regular.ttf').existsSync()
    ? File('assets/fonts/IBMPlexSansArabic-Regular.ttf').readAsBytesSync()
    : null;

BridgeResult _notes(int rows, {Paper? paper}) => const PlateBridge().notesSheet(
      sheetNo: 'S-01',
      project: referenceProject().name,
      notes: <String>[for (var i = 0; i < rows; i++) 'note $i: a line'],
      paper: paper ?? const Paper(size: PaperSize.a1, landscape: true),
    );

void main() {
  test('S-01 on A2 exports, and its refusal no longer says 783', () {
    const Paper a2 = Paper(size: PaperSize.a2, landscape: true);
    final BridgeResult r = _notes(25, paper: a2);
    final ExportResult out =
        const PlateExporter().write(r.plates, size: PaperSize.a2, fontTtf: _face());
    expect(out.ok, isTrue, reason: out.refusals.join(' | '));
    expect(out.pdfs, isNotEmpty);
    expect(out.refusals.join(' '), isNot(contains('783')));
  });

  test('S-01 on A1 is what it was: 25 notes one sheet, 56 two', () {
    for (final (int rows, int sheets) in <(int, int)>[(25, 1), (55, 1), (56, 2)]) {
      final BridgeResult r = _notes(rows);
      expect(r.plates, hasLength(sheets),
          reason: '$rows notes printed as ${r.plates.length} plates');
    }
  });

  test('the real S-01 carries its real notes onto A2', () {
    // Built the way the app builds it: the notes come from the stair detail's
    // own checks, not from a fixture, so a plate that prints placeholder text
    // fails here rather than looking composed.
    final AppState app = AppState(isAr: false, webFonts: false);
    app.openProject(referenceProject());
    addTearDown(app.dispose);
    final BridgeResult r = const PlateBridge().stairSheet(
      model: app.model!,
      project: app.project!,
      fcu: 30,
      fy: 420,
      paper: const Paper(size: PaperSize.a2, landscape: true),
    );
    expect(r.refusals, isEmpty, reason: r.refusals.join(' | '));
    expect(r.plates, hasLength(2));
    final ExportResult out = const PlateExporter()
        .write(<BridgePlate>[r.plates[1]], size: PaperSize.a2, fontTtf: _face());
    expect(out.ok, isTrue, reason: out.refusals.join(' | '));
    expect(out.pdfs, hasLength(1));
  });

  test('a refusal says the paper, the size it needs and which way it is over',
      () {
    // A table built for A1, asked to print on A4: over on width, and the
    // sentence has to say so rather than print two sizes and stop.
    final BridgeResult r = _notes(5);
    final ExportResult out =
        const PlateExporter().write(r.plates, size: PaperSize.a4, fontTtf: _face());
    expect(out.ok, isFalse);
    final String why = out.refusals.join(' ');
    expect(why, contains('A4'));
    expect(why, contains('needs'));
    expect(why, contains('mm wider than the box'),
        reason: 'the sentence must say which dimension is over: $why');
  });
}
