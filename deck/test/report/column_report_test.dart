// The column sheet: one group, the section the engine sized, and the bars it
// designed on it.
//
// The column could be designed and not reported - `ColumnsDesign` sizes a group
// and nothing put it on paper. The test holds every printed number against the
// group it came from, and holds the drawing against the same group: one circle
// per bar the engine designed, drawn as the page's own marks - a section that
// prints at A1 must not soften at A1.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/circular_column.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/painters/column_section_geometry.dart';
import 'package:astruct/painters/column_section_painter.dart';
import 'package:astruct/engine/input/tools/bar_schedule.dart';
import 'package:astruct/report/column_report.dart';
import 'package:astruct/report/arabic_shape.dart';
import 'package:astruct/report/report_shell.dart';
import 'package:astruct/theme/tokens.dart';
import '../support/out.dart';
import '../support/pdf_streams.dart';
import '../fixtures/cover_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final ColumnsConfig config = ColumnsConfig(
    brace: BraceState.unbraced,coverMm: testCoverMm, 
    fcu: 30,
    fy: 400,
    topEndCase: ColumnEndCase.two,
    bottomEndCase: ColumnEndCase.one,
  );
  final ColumnsDesign design = ColumnsDesign(config, [
    const ColumnLocation(
      id: 1,
        xIndex: 0,
        yIndex: 0,
      type: ColumnType.interior,
      reactionKN: 1500,
        deadKN: null,
        baseDeadKN: null,
      mxKNm: 60,
      myKNm: 40,
    ),
  ]);
  final ColumnGroupResult group = design.groups.first;

  setUpAll(() {
    expect(design.groups, isNotEmpty,
        reason: 'the engine refused the design and sized no group');
  });

  test('the tie row carries its call, in brackets, in millimetres', () {
    // Spelled out as a sentence the call wrapped in the value cell and left
    // "m, then @200" alone on the next line, which reads as 800 metres. The row
    // prints the call the plan draws, and the confined length is in mm inside
    // the brackets, with the unit column saying mm beside it.
    final (String, String, String, String, String) ties = ColumnSheet.rows(group)
        .firstWhere((r) => r.$1 == 'Ties');
    final String call = 'Ø${group.stirrupDiaMm.round()}'
        '@${group.stirrupEndMm.round()} (${group.confineLengthMm.round()})'
        '${group.stirrupEndMm == group.stirrupMidMm ? '' : '/@${group.stirrupMidMm.round()}'}';
    expect(ties.$2, call);
    expect(ties.$3, 'mm');
    expect(ties.$2, isNot(contains(' over ')));
    // And the steel area row is a number, not a call: it can never be read as a
    // bar with a diameter.
    final (String, String, String, String, String) area = ColumnSheet.rows(group)
        .firstWhere((r) => r.$1 == 'Steel provided  As');
    expect(double.tryParse(area.$2), isNotNull);
  });

  test('only the bar rows draw, one each, and each its own diameter', () {
    // The sheet drew a 16 mm bar beside the steel area, because a position in
    // the row list said "this one". The rows that are a bar are named, and the
    // two of them are the bars and the tie - nothing else, once each.
    final List<String> labels = ColumnSheet.rows(group).map((r) => r.$1).toList();
    final Map<String, (ScheduleShape, double, int)> bars =
        ColumnSheet.barRows(group);
    expect(bars.keys.toSet(), <String>{'Bars', 'Ties'});
    for (final String k in bars.keys) {
      expect(labels.where((l) => l == k).length, 1,
          reason: '$k appears once in the row list, so its shape is drawn once');
    }
    // The two rows are different bars: a straight 16 and a closed 8, so neither
    // can take the other's drawing.
    final (ScheduleShape sBars, double dBars, int nBars) = bars['Bars']!;
    final (ScheduleShape sTies, double dTies, int nTies) = bars['Ties']!;
    expect(sBars, ScheduleShape.straight);
    expect(sTies, ScheduleShape.closedLink);
    expect(dBars, group.barDiaMm);
    expect(dTies, group.stirrupDiaMm);
    expect(dBars, isNot(equals(dTies)));
    expect(nBars, group.barCount);
    expect(nTies, 1);
    // And no row that is not in the map may draw: the steel area is square
    // millimetres, and a bar beside it is a lie.
    for (final String k in <String>['Steel provided  As', 'Steel ratio  \u03bc']) {
      expect(bars.containsKey(k), isFalse, reason: '$k is not a bar');
    }
  });

  test('every number on the sheet is the group\'s own field', () {
    final rows = ColumnSheet.rows(group);
    final Map<String, String> byLabel = {
      for (final r in rows) r.$1: r.$2,
    };
    expect(byLabel['Axial load  Pu'], group.puKN.toStringAsFixed(1));
    expect(byLabel['Magnified axial  Pd'], group.pdKN.toStringAsFixed(1));
    expect(byLabel['Axial capacity  P cap'], group.pCapKN.toStringAsFixed(1));
    expect(byLabel['Design moment  Mx'], group.mdXKNm.toStringAsFixed(1));
    expect(byLabel['Design moment  My'], group.mdYKNm.toStringAsFixed(1));
    expect(byLabel['Steel provided  As'],
        group.asProvidedMm2.toStringAsFixed(0));
    expect(
      byLabel['Bars'],
      '${group.barCount} Ø${group.barDiaMm.round()}',
    );
    // The two sizes the section is dimensioned by, from the group.
    expect(group.bMm, greaterThan(0));
    expect(group.hMm, greaterThan(0));
    expect(rows.length, 12);
  });

  test('the section carries one circle per bar the engine designed', () {
    final ColumnSectionPainter p = ColumnSectionPainter(
      bMm: group.bMm,
      hMm: group.hMm,
      barCount: group.barCount,
      coverMm: config.coverMm,
      barDiaMm: group.barDiaMm,
      tieDiaMm: group.stirrupDiaMm,
      t: AppTokens.light,
    );
    final List<Offset> bars = p.barPositions();
    expect(bars.length, group.barCount);
    // Every bar inside the section, and inside the tie.
    final double inset = config.coverMm + group.stirrupDiaMm;
    for (final Offset b in bars) {
      expect(b.dx, greaterThanOrEqualTo(inset - 1e-6));
      expect(b.dx, lessThanOrEqualTo(group.bMm - inset + 1e-6));
      expect(b.dy, greaterThanOrEqualTo(inset - 1e-6));
      expect(b.dy, lessThanOrEqualTo(group.hMm - inset + 1e-6));
    }
    expect(
      ColumnSectionPainter.barCallFor(
        barCount: group.barCount,
        barDiaMm: group.barDiaMm,
        tieDiaMm: group.stirrupDiaMm,
      ),
      contains('${group.barCount} Ø${group.barDiaMm.round()}'),
    );
  });

  test('the drawing carries both tie spacings, not just the tight one', () {
    // The defect he caught: the drawing said Ø8@100 and the row said 100/200, so
    // a bar-bender reading the drawing tied the whole column at 100 - or, worse,
    // a drawing saying only @200 where the joint is at 100. Both go on the call.
    final String call = ColumnSectionPainter.barCallFor(
      barCount: group.barCount,
      barDiaMm: group.barDiaMm,
      tieDiaMm: group.stirrupDiaMm,
      tieEndMm: group.stirrupEndMm,
      tieMidMm: group.stirrupMidMm,
      confineLengthMm: group.confineLengthMm,
    );
    expect(call, contains('@${group.stirrupEndMm.round()}'));
    expect(call, contains('@${group.stirrupMidMm.round()}'));
    expect(call, contains('${group.confineLengthMm.round()}'));
    // And the row says the same two numbers.
    final Map<String, String> byLabel = {
      for (final r in ColumnSheet.rows(group)) r.$1: r.$2,
    };
    expect(byLabel['Ties'], contains('@${group.stirrupEndMm.round()}'));
    expect(byLabel['Ties'], contains('@${group.stirrupMidMm.round()}'));
  });

  test('a circular column is drawn round, not as a square', () {
    // The same painter, told the shape: a 600 mm round column's bars sit on a
    // circle of radius D/2 - cover - tie - bar/2, and every one of them is the
    // same distance from the centre. A painter that only knows Rect puts them
    // on a square, and nothing on the sheet says so.
    const double d = 600;
    const double cover = 25;
    const double tie = 8;
    const double bar = 16;
    final ColumnSectionPainter p = ColumnSectionPainter(
      bMm: d,
      hMm: d,
      barCount: 10,
      coverMm: cover,
      barDiaMm: bar,
      tieDiaMm: tie,
      shape: ColumnShape.circular,
      t: AppTokens.light,
    );
    final List<Offset> bars = p.barPositions();
    expect(bars.length, 10);
    final double expected = d / 2 - (cover + tie + bar / 2);
    // Every bar, not the first one: a bar off its circle is a bar the ties do
    // not hold.
    for (var i = 0; i < bars.length; i++) {
      final Offset b = bars[i];
      final double r = math.sqrt(
        math.pow(b.dx - d / 2, 2) + math.pow(b.dy - d / 2, 2),
      );
      expect(r, closeTo(expected, 1e-6), reason: 'bar $i is off the circle');
    }
    // Ten distinct places, none of them on top of another.
    expect(bars.toSet().length, 10);
  });

  test('a sheet with no size refuses instead of drawing a blank', () async {
    // The section nobody entered: the painter draws nothing, the sheet says why.
    final ColumnSectionPainter none = ColumnSectionPainter(
      bMm: 0,
      hMm: 0,
      barCount: 0,
      coverMm: 25,
      barDiaMm: 16,
      tieDiaMm: 8,
      t: AppTokens.light,
    );
    expect(none.isEmpty, isTrue);
    expect(none.barPositions(), isEmpty);
    expect(
      await ColumnSectionPainter.png(
        bMm: 0,
        hMm: 0,
        barCount: 0,
        coverMm: 25,
        barDiaMm: 16,
        tieDiaMm: 8,
        t: AppTokens.light,
      ),
      isNull,
    );
  });

  test('the section is marks in paper millimetres, at the size it prints', () {
    // The section used to be a PNG on the sheet: a picture that softens when
    // the sheet is printed at A1, and a second layout beside the painter's.
    // The geometry is the one list of marks the page draws, so what it says
    // here is what the sheet says.
    const double paperH = 150;
    final double paperW = ColumnSectionGeometry.widthMmFor(
      paperH: paperH,
      bMm: group.bMm,
      hMm: group.hMm,
      shape: ColumnShape.rectangular,
    );
    final ColumnSectionGeometry g = ColumnSectionGeometry.build(
      paperW: paperW,
      paperH: paperH,
      bMm: group.bMm,
      hMm: group.hMm,
      barCount: group.barCount,
      coverMm: config.coverMm,
      barDiaMm: group.barDiaMm,
      tieDiaMm: group.stirrupDiaMm,
    );
    expect(g.scale, greaterThan(0));
    // One filled dot per bar the engine designed, and nothing else filled.
    final List<SheetCircle> bars =
        g.marks.whereType<SheetCircle>().where((c) => c.filled).toList();
    expect(bars.length, group.barCount);
    // A square column: the concrete and the tie are two rectangles, and no
    // circle is left over from the round layout.
    expect(g.marks.whereType<SheetRect>().length, 2,
        reason: 'the concrete and the tie at the cover');
    expect(g.marks.whereType<SheetCircle>().where((c) => !c.filled), isEmpty);
    // The concrete, the tie and the dots are all on the paper.
    for (final SheetMark m in g.marks) {
      switch (m) {
        case SheetRect():
          expect(m.x, greaterThanOrEqualTo(0));
          expect(m.y, greaterThanOrEqualTo(0));
          expect(m.x + m.w, lessThanOrEqualTo(paperW + 1e-9));
          expect(m.y + m.h, lessThanOrEqualTo(paperH + 1e-9));
        case SheetCircle():
          expect(m.cx - m.r, greaterThanOrEqualTo(-1e-9));
          expect(m.cx + m.r, lessThanOrEqualTo(paperW + 1e-9));
          expect(m.cy - m.r, greaterThanOrEqualTo(-1e-9));
          expect(m.cy + m.r, lessThanOrEqualTo(paperH + 1e-9));
        case SheetLine():
          break;
      }
    }
    // The two dimensions are the group's own sizes, and they are labels: a
    // drawing that shows a shape with no numbers is not a drawing.
    final List<String> texts = g.labels.map((l) => l.text).toList();
    expect(texts, contains('${group.bMm.round()}'));
    expect(texts, contains('${group.hMm.round()}'));
  });

  test('a circular column gets its own sheet, and says what was not computed',
      () async {
    // The round engine: a check it never compared comes back `notComputed`, and
    // the sheet has to print that rather than a plausible number.
    const CircularColumnInput input = CircularColumnInput(
      diameterMm: 600,
      clearHeightMm: 3200,
      coverMm: 25,
      barDiaMm: 16,
      linkDiaMm: 8,
      bars: 10,
      // Entered by hand, as the engineer enters it: this test does not cover
      // any conversion of the number, because there is none on this path. The
      // circular column's link spacing is a design input the user types, and
      // the report prints it with .round() for the sheet. What is NOT covered
      // here is the beam path, where the spacing is read off the schedule row
      // and used to be filled with 0 when the row was missing; that is
      // test/engine/drawn_calls_links_say_when_absent_test.dart.
      linkSpacingMm: 200,
      puKn: 1800,
      mxKnm: 90,
      myKnm: 60,
      fcu: 30,
      fy: 400,
    );
    final CircularColumnResult result = circularColumnDesign(input);
    final rows = ColumnSheet.circularRows(result, input);
    final Map<String, String> byLabel = {for (final r in rows) r.$1: r.$2};
    expect(byLabel['Diameter  D'], '600');
    expect(byLabel['Bars'], '10 Ø16');
    // The capacity is either the engine's number or the words 'not computed'.
    final String cap = byLabel['Moment capacity']!;
    expect(
      cap == 'not computed' ||
          cap == result.capacityKnm!.toStringAsFixed(1),
      isTrue,
    );
    // Every check the engine ran is on the sheet with its own state.
    for (final c in result.checks) {
      expect(byLabel.containsKey('Check: ${c.name}'), isTrue,
          reason: 'check ${c.name} is missing from the sheet');
    }

    final List<int> bytes = await ColumnSheet.circularPdf(
      lang: 'en',
      project: Project(name: 'Nile building'),
      result: result,
      input: input,
    );
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    expect(imageCount(bytes), 0, reason: 'the section is drawn, not pasted');
    // A circle, a tie inside it and one dot per bar: path operators, and the
    // diameter as a label rather than a picture of one.
    expect(lineOperators(bytes), greaterThan(20));
    outputFile('column-circular-sample.pdf').writeAsBytesSync(bytes);
  });

  test('the Arabic sheet prints the position as a word, not backwards',
      () async {
    // The meta strip set its value in a right-to-left box while `_s` had
    // already shaped the run into the order the writer draws it: the second
    // reversal printed `يلخاد` for `داخلي` on every Arabic column sheet. The
    // word on the page is the shaped run, so that is what the text layer must
    // carry - read back out of the finished file, not asserted on the widget.
    final ColumnsDesign design = ColumnsDesign(config, [
      const ColumnLocation(
        id: 1,
        xIndex: 0,
        yIndex: 0,
        type: ColumnType.interior,
        reactionKN: 1500,
        deadKN: null,
        baseDeadKN: null,
        mxKNm: 60,
        myKNm: 40,
      ),
    ]);
    final List<int> bytes = await ColumnSheet.pdf(
      lang: 'ar',
      project: Project(name: 'Nile building'),
      group: design.groups.first,
      coverMm: config.coverMm,
    );
    final File tmp = outputFile('ar-column-position.pdf')
      ..writeAsBytesSync(bytes);
    // UTF-8 out of the tool: decoded as the system encoding, every Arabic
    // letter comes back as a byte, and the check would pass on nothing.
    final ProcessResult r = Process.runSync(
      'pdftotext',
      <String>[tmp.path, '-'],
      stdoutEncoding: utf8,
    );
    if (r.exitCode != 0) {
      // poppler is not installed: a missing tool is not a wrong sheet.
      return;
    }
    final String said = r.stdout as String;
    // The word on the page is the shaped run in reading order. `shapeArabic`
    // hands back the order the writer draws a left-to-right run in, and the
    // writer reverses an Arabic run again, so a page that carries the shaped
    // run as it comes out prints the word backwards - which is what it did.
    final String shaped = shapeArabic('داخلي');
    final String readingOrder = shaped.split('').reversed.join();
    expect(said.contains(shaped), isFalse,
        reason: 'the Position row is drawn in the order shapeArabic returned, '
            'and the writer reverses it again: the word prints backwards');
    expect(said.contains(readingOrder), isTrue,
        reason: 'the Position row is not on the Arabic sheet in reading order');
  });

  test('the Arabic refusal is printed in letters, and stays inside its frame',
      () async {
    // Two defects, one page. The refusal was set in the Latin face, which has
    // no Arabic glyphs, so the sheet printed the one line that says the column
    // must not be built as a row of empty boxes. And set as one Text it ran off
    // the sheet in a single line, because the writer wraps left to right.
    final ColumnsDesign forced = ColumnsDesign(
      config,
      [const ColumnLocation(
        id: 1,
        xIndex: 0,
        yIndex: 0,
        type: ColumnType.interior,
        reactionKN: 1500,
        deadKN: null,
        baseDeadKN: null,
        mxKNm: 60,
        myKNm: 40,
      )],
      overrides: const {'C1-G1:b': 200, 'C1-G1:h': 200},
    );
    final List<int> bytes = await ColumnSheet.pdf(
      lang: 'ar',
      project: Project(name: 'Nile building'),
      group: forced.groups.first,
      coverMm: config.coverMm,
    );
    final File tmp = outputFile('ar-column-refusal.pdf')
      ..writeAsBytesSync(bytes);
    final ProcessResult r = Process.runSync(
      'pdftotext',
      <String>['-bbox', tmp.path, '-'],
      stdoutEncoding: utf8,
    );
    if (r.exitCode != 0) return;
    final String xml = r.stdout as String;
    final RegExp word = RegExp(
      r'<word xMin="([\d.]+)" yMin="([\d.]+)" xMax="([\d.]+)" yMax="([\d.]+)">([^<]*)</word>',
    );
    final List<(String, double, double)> words = <(String, double, double)>[
      for (final RegExpMatch m in word.allMatches(xml))
        (m.group(5)!, double.parse(m.group(1)!), double.parse(m.group(3)!)),
    ];
    expect(words, isNotEmpty);
    // One word of the verdict, in either order the shaper can hand it back:
    // what is being held is that the verdict is on the page as letters at all.
    // `المنشور` is the published size's own word, and it appears nowhere else.
    final String shaped = shapeArabic('المنشور');
    final String readingOrder = shaped.split('').reversed.join();
    expect(
      words.any((w) => w.$1.contains(shaped) || w.$1.contains(readingOrder)),
      isTrue,
      reason: 'the refusal printed no Arabic letters: it is set in a face that '
          'has none, so the sheet says the column must not be built in boxes',
    );
    // And every word of it sits inside the paper: a sentence that runs off the
    // edge is a sentence with its last words missing. The width is the file's
    // own, not a constant: the same sheet prints on A4 and on A3.
    final RegExpMatch page =
        RegExp(r'<page width="([\d.]+)"').firstMatch(xml)!;
    final double pageWidth = double.parse(page.group(1)!);
    for (final (String text, double xMin, double xMax) in words) {
      expect(xMin, greaterThanOrEqualTo(10),
          reason: '"$text" starts off the left edge of the sheet');
      expect(xMax, lessThanOrEqualTo(pageWidth - 10),
          reason: '"$text" runs off the right edge of the sheet');
    }
  });

  test('a bar row keeps its bar count after the label is translated '
      '(future guard: passes on the code before the fix)', () {
    // `barRows` gives a row its bar shape by matching the row's own label, so a
    // label translated where it is written is a row that loses its bars. The
    // translator belongs at the print, and this holds the match: every bar row
    // is a row the sheet prints, exactly once.
    final ColumnsDesign design = ColumnsDesign(config, [
      const ColumnLocation(
        id: 1,
        xIndex: 0,
        yIndex: 0,
        type: ColumnType.interior,
        reactionKN: 1500,
        deadKN: null,
        baseDeadKN: null,
        mxKNm: 60,
        myKNm: 40,
      ),
    ]);
    final ColumnGroupResult group = design.groups.first;
    final Map<String, (ScheduleShape, double, int)> bars = ColumnSheet.barRows(group);
    final List<String> printed =
        ColumnSheet.rows(group).map((r) => r.$1).toList();
    for (final e in bars.entries) {
      expect(printed.where((l) => l == e.key), hasLength(1),
          reason: 'the bar row "${e.key}" is not a row the sheet prints, so its '
              'bars are drawn for no row');
      expect(e.value.$3, greaterThan(0),
          reason: 'the row "${e.key}" lost its bar count');
    }
  });

  test('a column that does not pass prints the refusal, not just the bars',
      () async {
    // The same column with its section typed down to 200: the steel ratio goes
    // over its ceiling. The sheet must say so in a sentence, not print bars and
    // leave the reader to notice.
    final ColumnsDesign forced = ColumnsDesign(
      config,
      [const ColumnLocation(
        id: 1,
        xIndex: 0,
        yIndex: 0,
        type: ColumnType.interior,
        reactionKN: 1500,
        deadKN: null,
        baseDeadKN: null,
        mxKNm: 60,
        myKNm: 40,
      )],
      overrides: const {'C1-G1:b': 200, 'C1-G1:h': 200},
    );
    final ColumnGroupResult bad = forced.groups.first;
    final String? said = ColumnSheet.verdict(bad);
    expect(said, isNotNull);
    expect(said, contains('NOT A DESIGN'));
    expect(bad.publishedCarriesDemand, isFalse);
    // And the sheet still builds, so the refusal can be read off it.
    final List<int> bytes = await ColumnSheet.pdf(
      lang: 'en',
      project: Project(name: 'Nile building'),
      group: bad,
      coverMm: config.coverMm,
    );
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });

  test('the sheet is one page, and it carries the section', () async {
    final List<int> bytes = await ColumnSheet.pdf(
      lang: 'ar',
      project: Project(name: 'Nile building'),
      group: group,
      coverMm: config.coverMm,
    );
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    expect(imageCount(bytes), 0, reason: 'the section is drawn, not pasted');
    expect(lineOperators(bytes), greaterThan(50),
        reason: 'the concrete, the tie, the bars and the dimensions are paths');
    outputFile('column-sheet-sample.pdf').writeAsBytesSync(bytes);
  });

  test('the sheet is set in one language, and a label carries one half', () async {
    // The engine's labels are bilingual for the card ('داخلي | interior'). On
    // paper the Latin half sat inside an Arabic run, the strip gave the run an
    // Arabic direction, and the writer embedded it right to left: the sheet
    // printed `roiretni`, which reads as a number and a word that is not a
    // word. The sheet takes its half of the label; the card keeps both.
    final RegExp arabic = RegExp(r'[\u0600-\u06FF\uFB50-\uFDFF\uFE70-\uFEFF]');

    ReportShell.paper.clear();
    await ColumnSheet.pdf(
      lang: 'ar',
      project: Project(name: 'Nile building'),
      group: group,
      coverMm: config.coverMm,
    );
    final List<String> ar = List<String>.of(ReportShell.paper);
    expect(ar, isNotEmpty);
    // A bilingual label never reaches the paper whole, and neither half of it
    // is printed in the other language.
    expect(ar.where((s) => s.contains('|')), isEmpty,
        reason: 'a two-language label was printed as one run');
    for (final String half in <String>['interior', 'edge', 'corner']) {
      expect(ar.where((s) => s.contains(half)), isEmpty,
          reason: 'the Arabic sheet takes the Arabic half of $half');
    }
    expect(ar.where((s) => arabic.hasMatch(s)), isNotEmpty,
        reason: 'the Arabic sheet is set in Arabic');

    ReportShell.paper.clear();
    await ColumnSheet.pdf(
      lang: 'en',
      project: Project(name: 'Nile building'),
      group: group,
      coverMm: config.coverMm,
    );
    final List<String> en = List<String>.of(ReportShell.paper);
    expect(en.where((s) => s.contains('interior')), isNotEmpty,
        reason: 'the English sheet takes the Latin half');
    expect(en.where((s) => arabic.hasMatch(s)), isEmpty,
        reason: 'the English sheet carries no Arabic');
    ReportShell.paper.clear();
  });
}
