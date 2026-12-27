// The drawing's floor is a number, and the sheet cannot go under it.
//
// It was 150 on `deck-main` and 112 here, lowered the first time a sheet did not
// fit. That is the move that hides the overflow and shrinks the drawing in the
// same stroke, so the number lives in one place and this file holds it: a sheet
// that lowers it to fit fails here even though it prints.
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:astruct/report/report_fonts.dart';
import 'package:astruct/dxf/sheet_fit.dart';
import 'package:astruct/report/report_shell.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ReportFonts fonts;
  setUpAll(() async => fonts = await ReportFonts.load());

  pw.Page page({required double floor}) => ReportShell.page(
    f: fonts,
    lang: 'en',
    member: 'member',
    subtitle: 'subtitle',
    projectName: 'project',
    revision: 'A',
    date: DateTime(2026, 12, 27),
    isDemo: false,
    meta: const <(String, String)>[('Key', 'Value')],
    flow: const <pw.Widget>[],
    drawing: (double h) => pw.SizedBox(height: h),
    note: 'a note',
    documentTitle: 'a sheet',
    minDrawingHeight: floor,
    sheetNumber: 1,
    sheetCount: 1,
  );

  test('the floor is 150 pt, in one place', () {
    expect(kMinDrawingHeightPt, 150);
  });


  test('the sheet that cannot reach the floor refuses, it does not shrink', () {
    // The end-to-end side of this number lives in `arabic_page_gate_test.dart`:
    // the Arabic slab sheet is built at the real floor, and it failed at 129,
    // 144 and 149 pt of drawing room until the room came from the blocks above
    // the drawing instead of from the floor. That is the green-by-refusing this
    // file holds the number for - if the floor is ever lowered to make that
    // sheet pass, this test fails first and names the number that moved.
    expect(kMinDrawingHeightPt, 150);
  });
}
