// The column sheet: one group, the section the engine sized, and the bars it
// designed on it.
//
// The column could be designed and not reported - `ColumnsDesign` sizes a group
// and nothing put it on paper. The test holds every printed number against the
// group it came from, and holds the drawing against the same group: one circle
// per bar the engine designed, and the section as an image at paper resolution.
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/circular_column.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/painters/column_section_painter.dart';
import 'package:astruct/engine/input/tools/bar_schedule.dart';
import 'package:astruct/report/column_report.dart';
import 'package:astruct/theme/tokens.dart';
import '../support/out.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final ColumnsConfig config = ColumnsConfig(
    fcu: 30,
    fy: 400,
    topEndCase: ColumnEndCase.two,
    bottomEndCase: ColumnEndCase.one,
  );
  final ColumnsDesign design = ColumnsDesign(config, [
    const ColumnLocation(
      id: 1,
      type: ColumnType.interior,
      reactionKN: 1500,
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

  test('the section is a PNG at the size it prints', () async {
    final Uint8List? png = await ColumnSectionPainter.png(
      bMm: group.bMm,
      hMm: group.hMm,
      barCount: group.barCount,
      coverMm: config.coverMm,
      barDiaMm: group.barDiaMm,
      tieDiaMm: group.stirrupDiaMm,
      t: AppTokens.light,
    );
    expect(png, isNotNull);
    expect(png!.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
    final ByteData v = ByteData.sublistView(png);
    expect(v.getUint32(20), 543); // 46 mm at 300 dpi
    expect(v.getUint32(16), inInclusiveRange(100, 700));
    outputFile('column-section.png').writeAsBytesSync(png);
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
    expect(String.fromCharCodes(bytes).contains('/Subtype/Image'), isTrue);
    outputFile('column-circular-sample.pdf').writeAsBytesSync(bytes);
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
        type: ColumnType.interior,
        reactionKN: 1500,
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
    expect(String.fromCharCodes(bytes).contains('/Subtype/Image'), isTrue);
    outputFile('column-sheet-sample.pdf').writeAsBytesSync(bytes);
  });
}
