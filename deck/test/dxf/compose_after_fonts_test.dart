import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/dxf_document.dart';
import 'package:astruct/dxf/sheet_compose.dart';
import 'package:astruct/dxf/sheet_frame.dart';
import 'package:astruct/dxf/sheet_register.dart';
import 'package:astruct/report/report_fonts.dart';

// The order that made S-10 print 1:20 in the first test of a file and 1:25 in
// the ones after it: PlatePage.pdf loads the fonts as a side effect, so the
// first plate composed in a file was laid out on the 0.7 em estimate and the
// rest on the font. A test whose answer depends on which test ran first is not
// a test, it is a coin.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await ReportFonts.load();
  });

  SheetComposer composer() => SheetComposer(
        frame: SheetFrame(
          paper: SheetRegister.coverPaper,
          title: 'COVER AND INDEX',
          number: 'S-00',
          scale: SheetFrame.noScale,
          project: 'Building A',
          date: DateTime(2026, 1, 1),
          language: SheetLanguage.arabic,
          scheduleColumnMm: 0,
        ),
      );

  test('a sheet composed after the fonts says it was measured', () {
    final c = composer()..place(SheetRegister.coverSheet(
        project: 'Building A', date: DateTime(2026, 1, 1)), label: 'الفهرس');
    c.build();
    expect(c.measuredByEstimate, isFalse,
        reason: 'the plate was laid out on an estimated letter width');
  });

  test('and a sheet composed before them says so, which is the control', () {
    final saved = DxfDocument.measureText;
    DxfDocument.measureText = null;
    try {
      final c = composer()..place(SheetRegister.coverSheet(
          project: 'Building A', date: DateTime(2026, 1, 1)), label: 'الفهرس');
      c.build();
      expect(c.measuredByEstimate, isTrue,
          reason: 'a plate composed without a font reported itself measured');
    } finally {
      DxfDocument.measureText = saved;
    }
  });
}
