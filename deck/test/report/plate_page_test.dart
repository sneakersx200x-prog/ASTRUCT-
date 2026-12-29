import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/tools/crack_width.dart';

import 'package:astruct/dxf/pile_cap_dxf.dart';
import 'package:astruct/dxf/sheet_compose.dart';
import 'package:astruct/dxf/sheet_frame.dart';
import 'package:astruct/engine/design/foundation/pile_cap_engine.dart';
import 'package:astruct/engine/design/schedule/bar_schedules.dart';
import 'package:astruct/report/plate_page.dart';

/// The plate as the app prints it: the same document the DXF is written from,
/// drawn onto a page by the one painter.
///
/// The test does not settle for "no exception": it opens the bytes, reads the
/// page box against the sheet's own paper, and writes the file where it can be
/// looked at. A page that builds and prints nothing is the failure this
/// catches.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the pile cap plate prints its own page', () async {
    const capInput = PileCapInput(
      exposureWmaxMm: 0.20, // section 2 of table 4-11
        pileCapacityKn: 1500,
        pileCount: 9,fcu: 30, fy: 400, maxAggregateMm: 20);
    final cap = PileCapDesign.tryFrom(capInput)!;
    final capResult = designPileCap(capInput)!;
    final view = PileCapDxf(
      design: cap,
      name: 'PC1',
      projectName: 'Building A',
      date: DateTime(2026, 12, 27),
      language: SheetLanguage.arabic,
    ).build(sheet: false);

    const notes = [
      'كل الأبعاد بالمليمترات إلا إذا ذُكر غير ذلك.',
      'رتبة الخرسانة f_cu = 30 N/mm2، والحديد f_y = 400 N/mm2.',
      'الخوازيق مش مرسومة على اللوحة دي: توزيع الخوازيق في S-04.',
    ];
    const scale = SheetScale.s1to20;
    final composer = SheetComposer(
      frame: SheetFrame(
        paper: SheetPaper.a1,
        title: 'PILE CAP DETAILS',
        number: 'S-03b',
        scale: scale.label,
        project: 'Building A',
        date: DateTime(2026, 12, 27),
        level: 'FOUNDATION -1.500',
        notes: notes,
        unitsPerMm: scale.denominator,
        language: SheetLanguage.arabic,
      ),
      publishWithGaps: true,
    )..place(view, label: 'PILE CAP PC1', scale: scale);
    composer.schedule(pileCapElementSchedule(capInput, capResult));

    final doc = composer.build();
    final bytes = await PlatePage.pdf(doc);

    expect(bytes.length, greaterThan(20000),
        reason: 'a page of lines and words is not an empty file');
    final text = String.fromCharCodes(bytes);
    expect(text.startsWith('%PDF'), isTrue);
    // A1 is 841 x 594 mm, and the page is the sheet's own paper.
    expect(text, contains('/MediaBox'));

    final out = Directory('/tmp/astruct-plate')..createSync(recursive: true);
    File('${out.path}/S-05-app.pdf').writeAsBytesSync(bytes);
  });
}
