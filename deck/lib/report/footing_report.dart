import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'identity.dart';
import '../engine/design/foundation/footing_engine.dart';
import '../engine/input/project/project.dart';
import '../engine/input/tools/bar_schedule.dart';
import '../painters/footing_plan_painter.dart';
import '../theme/tokens.dart';
import 'bar_shape.dart';
import 'doc_digits.dart';
import 'footing_plan_page.dart';
import 'doc_l10n.dart';
import 'report_fonts.dart';
import 'report_shell.dart';

/// The height the plan is drawn for, in points: 56 mm of paper.
/// The tallest the plan is drawn. It was 56 mm - the size the picture was
/// authored at - and on an A3 sheet that left most of the drawing area empty.
/// The plan is page elements now, so a bigger plan keeps its 2.6 mm numbers.
const double _footingPlanPaperHeight = 150 / 25.4 * 72;

/// One footing as a sheet: the size it came out at, the pressure it carries,
/// the two moments, the two depths, the bottom mesh in both directions, and the
/// quantities - every number a field of the engine's own result.
///
/// The steel is a grid, not a list: `barsB` lines at `spacingB` one way and
/// `barsL` at `spacingL` the other, which is what a footing's bottom mat is.
/// The central band cl 6-59 densifies is drawn at the width the engine
/// computed, because a mat drawn evenly is a mat that under-provides in it.
/// What the sheet got when it asked for a plan: one of two states, and no way to
/// read the image without having dealt with the refusal. A nullable `png` lets a
/// caller paint a blank box and never notice; this makes the compiler ask.
sealed class FootingPlan {
  const FootingPlan();
}

class FootingPlanDrawn extends FootingPlan {
  const FootingPlanDrawn(this.plan, {this.bandNote});

  /// The plan the sheet draws, as the marks it is made of. The page takes them
  /// as its own elements: a plan that prints at A3 is read at A3, and a picture
  /// of it softens there.
  final FootingPlanPainter plan;

  /// The line the plan carries when the central band covers the whole width:
  /// a reader looking for a densified band has to be told there is none.
  final String? bandNote;
}

class FootingPlanRefused extends FootingPlan {
  const FootingPlanRefused(this.reason);
  final String reason;
}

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
          // Outside the kern there is no bearing utilisation to compare: the
          // base is not wholly in compression and the pressure is refused, not
          // printed. The row says REVIEW and the next row carries the sentence.
          r.utilisation == null
              ? 'REVIEW'
              : (r.utilisation! <= 1 ? 'PASS' : 'FAIL'),
        ),
        (
          'Bearing utilisation',
          r.utilisation == null ? '—' : r.utilisation!.toStringAsFixed(3),
          '-',
          r.kernRefusal ?? 'max pressure / net allowable',
          r.utilisation == null
              ? 'REVIEW'
              : (r.utilisation! <= 1 ? 'PASS' : 'FAIL'),
        ),
        // The lateral case's own numbers, and the kern it is measured against.
        // The kern row above is the gravity one, measured on the gravity
        // moments; these are the earthquake's, and one does not stand for the
        // other.
        if (r.equilibrium != null && r.equilibrium!.computed) ...[
          (
            'Lateral case',
            r.equilibrium!.lateralCaseName ?? '—',
            '-',
            'the case that gave this footing its largest shear',
            'DESIGN',
          ),
          (
            'Shear at the base  H',
            r.equilibrium!.horizontalKN?.toStringAsFixed(1) ?? '—',
            'kN',
            'at the base of the column, from the lateral case',
            'DESIGN',
          ),
          (
            'Moment at the base  M',
            r.equilibrium!.momentKNm?.toStringAsFixed(1) ?? '—',
            'kN·m',
            'above the base, so the footing turns over on it',
            'DESIGN',
          ),
          (
            'Axial  N + pad + soil',
            r.equilibrium!.resistingKN?.toStringAsFixed(1) ?? '—',
            'kN',
            'the axial plus the pad and the soil that hold the footing down',
            'DESIGN',
          ),
          (
            'Eccentricity  e / B',
            r.equilibrium!.eccentricityRatio?.toStringAsFixed(3) ?? '—',
            '-',
            r.equilibrium!.kern.note(),
            r.equilibrium!.outsideKern == true ? 'REVIEW' : 'PASS',
          ),
        ],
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
          'Steel required  B direction',
          r.asB.toStringAsFixed(0),
          'mm²',
          '${r.barsB} Ø${barDiaMm.round()} @${r.spacingB.toStringAsFixed(0)}',
          'DESIGN',
        ),
        (
          'Steel required  L direction',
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

  /// The plan, as one of two states: drawn, or refused with its reason.
  static Future<FootingPlan> plan({
    required FootingResult r,
    required double coverMm,
    required double barDiaMm,
    String lang = 'en',
  }) async {
    if (r.sizeBM <= 0 || r.sizeLM <= 0 || r.barsB <= 0 || r.barsL <= 0) {
      return FootingPlanRefused(
        docTr(lang, 'NO PLAN: the footing has no size or no mesh, so the sheet '
            'has no plan to draw. Enter the load and the soil pressure and '
            'print again.'),
      );
    }
    final FootingPlanPainter plan = FootingPlanPainter(
      sizeBM: r.sizeBM * 1000,
      sizeLM: r.sizeLM * 1000,
      columnBMm: r.columnBMm,
      columnHMm: r.columnHMm,
      barsB: r.barsB,
      barsL: r.barsL,
      spacingBMm: r.spacingB,
      spacingLMm: r.spacingL,
      coverMm: coverMm,
      barDiaMm: barDiaMm,
      bandWidthMm: r.bandWidthBMm,
      t: AppTokens.light,
    );
    if (plan.isEmpty) {
      return FootingPlanRefused(
        docTr(lang, 'NO PLAN: the plan has nothing to draw.'),
      );
    }
    // cl 6-59's band is a width the short-direction steel is densified in. When
    // that width reaches the whole footing there is no band to densify, and the
    // mat is uniform - which the drawing cannot show, so it says it.
    final double shortMm = (r.sizeBM < r.sizeLM ? r.sizeBM : r.sizeLM) * 1000;
    final String? bandNote = r.bandWidthBMm >= shortMm
        ? docTr(lang, 'the central band covers the full width, so the '
            'short-direction steel is uniform')
        : null;
    return FootingPlanDrawn(plan, bandNote: bandNote);
  }

  /// The rows of [rows] that are a bar, by label: the shape, the diameter and
  /// the count of bars the row describes.
  ///
  /// The footing's two directions are two bars, each its own count - never one
  /// shape shared by both because both are called steel.
  static Map<String, (ScheduleShape, double, int)> barRows(
    FootingResult r, {
    required double barDiaMm,
  }) =>
      <String, (ScheduleShape, double, int)>{
        'Steel required  B direction':
            (ScheduleShape.straight, barDiaMm, r.barsB),
        'Steel required  L direction':
            (ScheduleShape.straight, barDiaMm, r.barsL),
      };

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
    FootingPlan? plan,
  }) {
    return ReportShell.page(
      f: f,
      lang: lang,
      member: docTr(lang, member),
      subtitle: docTr(lang, 'ECP 203-2025 · isolated footing · one pad'),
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
            if (plan is FootingPlanRefused)
              pw.LayoutBuilder(
                builder: (pw.Context ctx, pw.BoxConstraints? c) =>
                    ReportShell.paragraph(
                  ctx,
                  lang,
                  plan.reason,
                  pw.TextStyle(
                    font: ReportShell.isArabic(lang) ? f.arabic : f.latin,
                    fontSize: 9,
                    color: PdfColors.black,
                  ),
                  maxWidth: c?.maxWidth ?? ReportShell.pageWidth,
                ),
              )
            else if (plan is FootingPlanDrawn)
              footingPlanWidget(
                fonts: f,
                plan: plan.plan,
                heightPt: height < _footingPlanPaperHeight
                    ? height
                    : _footingPlanPaperHeight,
              ),
            if (plan is FootingPlanDrawn && plan.bandNote != null) ...[
              pw.SizedBox(height: 4),
              // A rule explained to the reader, in the sheet's own language:
              // shaped and set in the Arabic face. Arabic set in the Latin
              // face is a row of boxes, which is worse than English.
              pw.Text(
                ReportShell.say(lang, plan.bandNote!),
                style: pw.TextStyle(
                  font: ReportShell.isArabic(lang) ? f.arabic : f.latin,
                  fontSize: 7,
                  color: PdfColors.black,
                ),
              ),
            ],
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
            pw.SizedBox(height: 2),
            // B and L are direction symbols, not words: they stay Latin, and
            // the sheet says in the reader's own language which direction each
            // one is. A reader who has to work out that B is the short side is
            // reading the mat backwards.
            pw.Text(
              ReportShell.say(
                lang,
                'B is the short direction of the pad, L is the long one',
              ),
              // Set through the fonts' own styles, which carry the other face
              // behind the one they lead with: this line says B and L, and an
              // Arabic face has no Latin letters in it, so a style that names
              // only the Arabic face printed the two letters as nothing.
              style: ReportShell.isArabic(lang)
                  ? f.ar(7, color: PdfColors.black)
                  : f.t(7, color: PdfColors.black),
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
          for (final (String, String, String, String, String) r
              in rows(result, barDiaMm: barDiaMm).skip(5).take(6))
            if (barRows(result, barDiaMm: barDiaMm)[r.$1]
                case (ScheduleShape shape, double dia, int n)?)
              ReportShell.steelRow(
                f, lang, r.$1, docNumber(lang, r.$2), r.$3, r.$4, r.$5,
                shape: shape,
                diaMm: dia,
                barCount: n,
              )
            else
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
      minDrawingHeight: plan is FootingPlanDrawn ? 150 : 0,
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
      author: kAppName,
      creator: kAppName,
      producer: kAppName,
    );
    final FootingPlan plan = await FootingSheet.plan(
      r: result,
      coverMm: coverMm,
      barDiaMm: barDiaMm,
      lang: lang,
    );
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
      plan: plan,
    ));
    return doc.save();
  }
}
