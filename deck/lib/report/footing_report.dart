import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../engine/design/foundation/footing_engine.dart';
import '../engine/input/project/project.dart';
import '../painters/footing_plan_painter.dart';
import '../theme/tokens.dart';
import 'doc_digits.dart';
import 'doc_l10n.dart';
import 'report_fonts.dart';
import 'report_shell.dart';

/// The height the plan is drawn for, in points: 56 mm of paper.
const double _footingPlanPaperHeight = 56 / 25.4 * 72;

/// One footing as a sheet: the size it came out at, the pressure it carries,
/// the two moments, the two depths, the bottom mesh in both directions, and the
/// quantities - every number a field of the engine's own result.
///
/// The steel is a grid, not a list: `barsB` lines at `spacingB` one way and
/// `barsL` at `spacingL` the other, which is what a footing's bottom mat is.
/// The central band cl 6-59 densifies is drawn at the width the engine
/// computed, because a mat drawn evenly is a mat that under-provides in it.
class FootingSheet {
  const FootingSheet._();

  /// The numbers on the sheet, as (label, value, unit, note, tag).
  static List<(String, String, String, String, String)> rows(
    FootingResult r, {
    required double barDiaMm,
  }) =>
      <(String, String, String, String, String)>[
        (
          'Footing  B × L',
          '${r.sizeBM.toStringAsFixed(2)} × ${r.sizeLM.toStringAsFixed(2)}',
          'm',
          'from the allowable bearing pressure',
          'DESIGN',
        ),
        (
          'Thickness  h',
          r.thicknessMm.toStringAsFixed(0),
          'mm',
          'the deepest of punching, one-way shear and flexure',
          'DESIGN',
        ),
        (
          'Net allowable pressure',
          r.netAllowable.toStringAsFixed(1),
          'kN/m²',
          'from the soil report',
          'CODE',
        ),
        (
          'Max pressure under the pad',
          r.maxPressure.toStringAsFixed(1),
          'kN/m²',
          'against the net allowable',
          r.utilisation <= 1 ? 'PASS' : 'FAIL',
        ),
        (
          'Bearing utilisation',
          r.utilisation.toStringAsFixed(3),
          '-',
          'max pressure / net allowable',
          r.utilisation <= 1 ? 'PASS' : 'FAIL',
        ),
        (
          'Moment  B direction',
          r.momentB.toStringAsFixed(1),
          'kN·m',
          'at the column face, per metre',
          'DESIGN',
        ),
        (
          'Moment  L direction',
          r.momentL.toStringAsFixed(1),
          'kN·m',
          'at the column face, per metre',
          'DESIGN',
        ),
        (
          'Depth required',
          r.dRequired.toStringAsFixed(0),
          'mm',
          'punching ${r.dPunching.toStringAsFixed(0)}, '
              'shear ${r.dShear.toStringAsFixed(0)}, '
              'flexure ${r.dFlexure.toStringAsFixed(0)}',
          'DESIGN',
        ),
        (
          'Steel  B direction',
          r.asB.toStringAsFixed(0),
          'mm²',
          '${r.barsB} Ø${barDiaMm.round()} @${r.spacingB.toStringAsFixed(0)}',
          'DESIGN',
        ),
        (
          'Steel  L direction',
          r.asL.toStringAsFixed(0),
          'mm²',
          '${r.barsL} Ø${barDiaMm.round()} @${r.spacingL.toStringAsFixed(0)}',
          'DESIGN',
        ),
        (
          'Central band  cl 6-59',
          r.bandWidthBMm.toStringAsFixed(0),
          'mm',
          'the band the short-direction steel is densified in',
          'CODE',
        ),
        (
          'Dowels',
          '${r.dowelCount}',
          '-',
          'from the column into the pad',
          'DESIGN',
        ),
        (
          'Steel  mesh / dowels',
          '${r.kgMesh.toStringAsFixed(1)} / ${r.kgDowels.toStringAsFixed(1)}',
          'kg',
          'total ${r.kgTotal.toStringAsFixed(1)} kg',
          'QUANTITY',
        ),
        (
          'Concrete',
          r.concreteM3.toStringAsFixed(2),
          'm³',
          'the pad only',
          'QUANTITY',
        ),
      ];

  /// Why the plan is not drawn, or null when it is.
  static String? planRefusal(FootingResult r) =>
      r.sizeBM <= 0 || r.sizeLM <= 0 || r.barsB <= 0 || r.barsL <= 0
          ? 'NO PLAN: the footing has no size or no mesh, so the sheet has no '
              'plan to draw. Enter the load and the soil pressure and print '
              'again.'
          : null;

  static pw.Page page({
    required ReportFonts f,
    required String lang,
    required Project project,
    required FootingResult result,
    required double coverMm,
    required double barDiaMm,
    String member = 'Footing',
    String revision = 'A',
    DateTime? date,
    bool isDemo = false,
    int sheetNumber = 1,
    int sheetCount = 1,
    Uint8List? planPng,
  }) {
    return ReportShell.page(
      f: f,
      lang: lang,
      member: docTr(lang, member),
      subtitle: 'ECP 203-2025 · isolated footing · one pad',
      projectName: project.name,
      revision: revision,
      date: date ?? DateTime.now(),
      isDemo: isDemo,
      meta: <(String, String)>[
        (
          'Pad',
          '${result.sizeBM.toStringAsFixed(2)} × '
              '${result.sizeLM.toStringAsFixed(2)} m',
        ),
        ('Depth', '${docNumber(lang, result.thicknessMm.toStringAsFixed(0))} mm'),
        (
          'Column',
          '${result.columnBMm.round()} × ${result.columnHMm.round()} mm',
        ),
        ('Cover', '${docNumber(lang, coverMm.toStringAsFixed(0))} mm'),
        ('Code', result.code),
      ],
      drawing: (double height) => pw.Center(
        child: pw.Column(
          mainAxisSize: pw.MainAxisSize.min,
          children: <pw.Widget>[
            if (planPng == null)
              pw.Text(
                docTr(lang, planRefusal(result) ?? 'NO PLAN'),
                style: pw.TextStyle(
                  font: f.latin,
                  fontSize: 9,
                  color: PdfColors.black,
                ),
              )
            else
              pw.Image(
                pw.MemoryImage(planPng),
                height: height < _footingPlanPaperHeight
                    ? height
                    : _footingPlanPaperHeight,
                fit: pw.BoxFit.contain,
              ),
            pw.SizedBox(height: 6),
            // The mesh, as the two lines the mat is: a grid in both directions,
            // each at its own spacing.
            pw.Text(
              'B: ${result.barsB} Ø${barDiaMm.round()}'
              '@${result.spacingB.toStringAsFixed(0)}   ·   '
              'L: ${result.barsL} Ø${barDiaMm.round()}'
              '@${result.spacingL.toStringAsFixed(0)}',
              style: pw.TextStyle(
                font: f.latin,
                fontSize: 8,
                color: PdfColors.black,
              ),
            ),
          ],
        ),
      ),
      flow: <pw.Widget>[
        ReportShell.section(f, lang, 'BEARING', <pw.Widget>[
          for (final r in rows(result, barDiaMm: barDiaMm).take(5))
            ReportShell.row(
                f, lang, r.$1, docNumber(lang, r.$2), r.$3, r.$4, r.$5),
        ]),
        ReportShell.section(f, lang, 'DESIGN', <pw.Widget>[
          for (final r in rows(result, barDiaMm: barDiaMm).skip(5).take(6))
            ReportShell.row(
                f, lang, r.$1, docNumber(lang, r.$2), r.$3, r.$4, r.$5),
        ]),
        ReportShell.section(f, lang, 'QUANTITIES', <pw.Widget>[
          for (final r in rows(result, barDiaMm: barDiaMm).skip(11))
            ReportShell.row(
                f, lang, r.$1, docNumber(lang, r.$2), r.$3, r.$4, r.$5),
        ]),
      ],
      note: docTr(
        lang,
        'Every number on this sheet is a field of the footing design: the size '
        'from the allowable pressure, the depth from the three checks, the mesh '
        'from the moments. The central band is the one cl 6-59 densifies.',
      ),
      documentTitle: docTr(lang, member),
      minDrawingHeight: planPng == null ? 0 : 150,
      sheetNumber: sheetNumber,
      sheetCount: sheetCount,
    );
  }

  static Future<Uint8List> pdf({
    required String lang,
    required Project project,
    required FootingResult result,
    required double coverMm,
    required double barDiaMm,
    String member = 'Footing',
    String revision = 'A',
    DateTime? date,
    bool isDemo = false,
  }) async {
    final ReportFonts f = await ReportFonts.load();
    final pw.Document doc = pw.Document(
      title: '$member — ${project.name}',
      author: 'ASTRUCT',
      creator: 'ASTRUCT',
      producer: 'ASTRUCT',
    );
    final Uint8List? planPng = planRefusal(result) == null
        ? await FootingPlanPainter.png(
            sizeBM: result.sizeBM * 1000,
            sizeLM: result.sizeLM * 1000,
            columnBMm: result.columnBMm,
            columnHMm: result.columnHMm,
            barsB: result.barsB,
            barsL: result.barsL,
            spacingBMm: result.spacingB,
            spacingLMm: result.spacingL,
            coverMm: coverMm,
            barDiaMm: barDiaMm,
            bandWidthMm: result.bandWidthBMm,
            t: AppTokens.light,
          )
        : null;
    doc.addPage(page(
      f: f,
      lang: lang,
      project: project,
      result: result,
      coverMm: coverMm,
      barDiaMm: barDiaMm,
      member: member,
      revision: revision,
      date: date,
      isDemo: isDemo,
      planPng: planPng,
    ));
    return doc.save();
  }
}
