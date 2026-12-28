import 'dart:async';
import 'dart:io';

import 'package:astruct/report/report_fonts.dart';
import 'package:astruct/report/sheet_pdf.dart';
import 'package:astruct/report/shop_sheet.dart';
import 'package:astruct/report/stair_sheet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;

import 'stair_sheet_data_test_support.dart';

/// The six sheets, rendered as pages and written to disk.
///
/// Every guard on these sheets measures the model - an extent, an overlap, an
/// ink ratio. None can see a word printed on another word, a mark on a mark, or
/// Arabic that turned the wrong way; those exist only on the page, and the page
/// exists only once it is rendered. Nobody has looked at one: StairSheetData is
/// built nowhere in lib, so these six have never been instantiated outside this
/// file.
///
/// The CI turns the PDFs into PNGs with pdftoppm and uploads them as
/// stair-sheets. The faults and the ink fraction are printed and not asserted:
/// they are what decides the next fix, and their author has no Dart.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the six sheets build and write a PDF each', () async {
    final d = stairSheetDataForTheSet();
    final fonts = await ReportFonts.load();
    final sheets = <String, ShopSheet>{
      'ST-01': stairSheet01(d: d, block: stairSheetBlock(sheet: 1, base: stairSetBlock, title: stairSetBlock.title), notes: stairSetNotes),
      'ST-02': stairSheet02(d: d, block: stairSheetBlock(sheet: 2, base: stairSetBlock, title: stairSetBlock.title), notes: stairSetNotes),
      'ST-03': stairSheet03(d: d, block: stairSheetBlock(sheet: 3, base: stairSetBlock, title: stairSetBlock.title), notes: stairSetNotes),
      'ST-04': stairSheet04(d: d, block: stairSheetBlock(sheet: 4, base: stairSetBlock, title: stairSetBlock.title), notes: stairSetNotes),
      'ST-05': stairSheet05(d: d, block: stairSheetBlock(sheet: 5, base: stairSetBlock, title: stairSetBlock.title), notes: stairSetNotes),
      'ST-06': stairSheet06(d: d, block: stairSheetBlock(sheet: 6, base: stairSetBlock, title: stairSetBlock.title), siteNotes: stairSetNotes),
    };
    final fallbacks = <String>[];
    Directory('build/sheets').createSync(recursive: true);
    for (final e in sheets.entries) {
      // ignore: avoid_print
      print('${e.key} faults=${e.value.faults.length} ink=${e.value.inkFraction}');
      expect(e.value.entities, isNotEmpty, reason: '${e.key} drew nothing');
      final captured = <String>[];
      await runZoned(() async {
        final doc = pw.Document();
        doc.addPage(shopSheetPage(sheet: e.value, fonts: fonts));
        File('build/sheets/${e.key}.pdf').writeAsBytesSync(await doc.save());
      }, zoneSpecification: ZoneSpecification(
        print: (self, parent, zone, line) => captured.add(line),
      ));
      // A glyph the face cannot draw is not a warning: the package fills its
      // place with a solid box, and the sheet goes to the client with a black
      // bar where a word was. The guard is the absence of the fallback message,
      // not the presence of the fonts: the fonts loaded fine when every glyph
      // on the page was a box.
      fallbacks.addAll(captured.where((l) => l.contains('Unable to find a font')));
    }
    expect(
      fallbacks,
      isEmpty,
      reason: 'a glyph the face cannot draw is printed as a solid box, and the '
          'sheet ships with a black bar where a word was: ${fallbacks.length} '
          'fallback(s), first: ${fallbacks.isEmpty ? '' : fallbacks.first}',
    );
  });
}
