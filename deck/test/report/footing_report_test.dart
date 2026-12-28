// The footing sheet: the pad, the mesh in both directions, and the numbers the
// footing engine designed it with.
//
// The steel is a grid: barsB lines at spacingB one way and barsL at spacingL the
// other. A painter that takes a list of bars draws a row and calls it a mat, so
// the test counts both directions and holds them against the engine.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/painters/footing_plan_painter.dart';
import 'package:astruct/engine/input/tools/bar_schedule.dart';
import 'package:astruct/report/footing_report.dart';
import 'package:astruct/theme/tokens.dart';
import '../support/out.dart';
import '../support/pdf_streams.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final FootingsConfig config = FootingsConfig(
qAllow: 200,
    foundingDepth: 1.5,
    fcu: 30,
    fy: 400,
    serviceRatio: 1.45,
      soilDensity: 18,
      concreteDensity: 25,
    );
  final FootingsDesign design = FootingsDesign(config, [
    const FootingInput(
      code: 'F1',
      type: FootingType.interior,
      puKN: 1500,
      deadKN: null,
      columnBMm: 400,
      columnHMm: 400,
      mxKNm: 40,
      myKNm: 30,
    ),
  ]);
  final FootingResult result = design.results.first;

  setUpAll(() {
    expect(design.results, isNotEmpty, reason: design.refusal ?? 'no design');
  });


  test('a bar row keeps its bar count after the label is translated', () {
    // The footing's two directions are two bars, matched to their rows by the
    // row's own label. A translated label there is a schedule with no bars.
    final Map<String, (ScheduleShape, double, int)> bars =
        FootingSheet.barRows(result, barDiaMm: config.footingBarMm);
    final List<String> printed =
        FootingSheet.rows(result, barDiaMm: config.footingBarMm)
            .map((r) => r.$1)
            .toList();
    for (final e in bars.entries) {
      expect(printed.where((l) => l == e.key), hasLength(1),
          reason: 'the bar row "${e.key}" is not a row the sheet prints');
      expect(e.value.$3, greaterThan(0));
    }
  });

  test('the plan prints the pad and the column, and the numbers are the engine\'s',
      () {
    // The plan is drawn twice - as a picture for the report and, later, as page
    // elements where it prints larger - so the numbers come from one place. This
    // holds that place to the footing the engine designed, not to a fixture: a
    // plan whose 2200 is typed on the drawing is a plan that keeps its 2200 when
    // the pad changes.
    final FootingPlanPainter p = FootingPlanPainter(
      sizeBM: result.sizeBM * 1000,
      sizeLM: result.sizeLM * 1000,
      columnBMm: result.columnBMm,
      columnHMm: result.columnHMm,
      barsB: result.barsB,
      barsL: result.barsL,
      spacingBMm: result.spacingB,
      spacingLMm: result.spacingL,
      coverMm: config.coverMm,
      barDiaMm: config.footingBarMm,
      bandWidthMm: result.bandWidthBMm,
      t: AppTokens.light,
    );
    expect(p.labelB, (result.sizeBM * 1000).round().toString());
    expect(p.labelL, (result.sizeLM * 1000).round().toString());
    expect(p.labelColumn,
        '${result.columnBMm.round()} × ${result.columnHMm.round()}');
  });

  test('the mesh is a grid in both directions, at the engine\'s counts', () {
    final FootingPlanPainter p = FootingPlanPainter(
      sizeBM: result.sizeBM * 1000,
      sizeLM: result.sizeLM * 1000,
      columnBMm: result.columnBMm,
      columnHMm: result.columnHMm,
      barsB: result.barsB,
      barsL: result.barsL,
      spacingBMm: result.spacingB,
      spacingLMm: result.spacingL,
      coverMm: config.coverMm,
      barDiaMm: config.footingBarMm,
      bandWidthMm: result.bandWidthBMm,
      t: AppTokens.light,
    );
    final (alongB, alongL) = p.mesh();
    expect(alongB.length, result.barsB);
    expect(alongL.length, result.barsL);
    // Each bar in the B direction runs along B and is spread across L: a row is
    // not a mat.
    expect(alongB.map((e) => e.$1.dy).toSet().length, result.barsB);
    expect(alongB.map((e) => e.$2.dx).toSet().length, 1);
    expect(alongL.map((e) => e.$1.dx).toSet().length, result.barsL);
    expect(alongL.map((e) => e.$2.dy).toSet().length, 1);
    // Every line of the mat is inside the pad.
    for (final (Offset a, Offset b) in <(Offset, Offset)>[...alongB, ...alongL]) {
      expect(a.dx, greaterThanOrEqualTo(0));
      expect(b.dx, lessThanOrEqualTo(result.sizeBM * 1000));
      expect(a.dy, greaterThanOrEqualTo(0));
      expect(b.dy, lessThanOrEqualTo(result.sizeLM * 1000));
    }
  });

  test('every number on the sheet is the result\'s own field', () {
    final Map<String, String> byLabel = {
      for (final r in FootingSheet.rows(result, barDiaMm: config.footingBarMm))
        r.$1: r.$2,
    };
    expect(
      byLabel['Footing  B × L'],
      '${result.sizeBM.toStringAsFixed(2)} × ${result.sizeLM.toStringAsFixed(2)}',
    );
    expect(byLabel['Thickness  h'], result.thicknessMm.toStringAsFixed(0));
    expect(byLabel['Bearing utilisation'],
        result.utilisation!.toStringAsFixed(3));
    expect(byLabel['Steel required  B direction'], result.asB.toStringAsFixed(0));
    expect(byLabel['Steel required  L direction'], result.asL.toStringAsFixed(0));
    expect(byLabel['Concrete'], result.concreteM3.toStringAsFixed(2));
  });

  test('the plan comes back as drawn or refused, and the compiler asks', () async {
    // The sealed result: a caller cannot read a png without having dealt with
    // the refusal, and a refused plan carries the sentence to show.
    final FootingPlan drawn = await FootingSheet.plan(
      r: result,
      coverMm: config.coverMm,
      barDiaMm: config.footingBarMm,
    );
    expect(drawn, isA<FootingPlanDrawn>());
    // The plan comes back as marks, not as a picture: the page draws them
    // itself, so a plan that prints at A3 stays sharp there.
    expect((drawn as FootingPlanDrawn).plan.isEmpty, isFalse);
    // The band covers the whole short side on this pad, so the sheet must say
    // the mat is uniform - a reader looking for a densified band is told there
    // is none.
    expect(drawn.bandNote, isNotNull);
    expect(drawn.bandNote, contains('uniform'));
  });

  test('the plan is a PNG at the size it prints', () async {
    final Uint8List? png = await FootingPlanPainter.png(
      sizeBM: result.sizeBM * 1000,
      sizeLM: result.sizeLM * 1000,
      columnBMm: result.columnBMm,
      columnHMm: result.columnHMm,
      barsB: result.barsB,
      barsL: result.barsL,
      spacingBMm: result.spacingB,
      spacingLMm: result.spacingL,
      coverMm: config.coverMm,
      barDiaMm: config.footingBarMm,
      bandWidthMm: result.bandWidthBMm,
      t: AppTokens.light,
    );
    expect(png, isNotNull);
    expect(png!.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
    final ByteData v = ByteData.sublistView(png);
    expect(v.getUint32(20), 661); // 56 mm at 300 dpi
    outputFile('footing-plan.png').writeAsBytesSync(png);
  });

  test('the sheet is one page and it carries the plan', () async {
    final List<int> bytes = await FootingSheet.pdf(
      lang: 'ar',
      project: Project(name: 'Nile building'),
      result: result,
      coverMm: config.coverMm,
      barDiaMm: config.footingBarMm,
    );
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    // Nothing on the sheet is a picture any more: the plan is the page's own
    // lines and the bar beside the steel row is page elements too.
    final String text = String.fromCharCodes(bytes);
    expect(text.contains('/Subtype/Image'), isFalse,
        reason: 'the sheet carries no raster at all');
    // And the plan is drawn: the pad's own rectangle and its mesh are path
    // operators in the page, not a picture of them. The page's content stream
    // is deflated, so the operators are counted after inflating it: counting
    // them in the compressed bytes counts whatever the compressor emitted.
    expect(lineOperators(bytes), greaterThan(50),
        reason: 'the pad, the mesh and the cover are path operators');
    outputFile('footing-sheet-sample.pdf').writeAsBytesSync(bytes);
  });
}
