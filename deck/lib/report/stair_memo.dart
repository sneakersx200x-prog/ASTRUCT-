// The design calculation memo: Arabic, A4, and every number traced.
//
// The memo is where a sentence has room. The sheets carry the clause number and
// the page; this carries the sentence behind them, the assumptions kept apart
// from the project data, and the arithmetic in the order it was done. Where the
// clause has not arrived, the cell prints a dash and the register says so at the
// bottom - a memo that fills a gap with a plausible number is worse than one
// that says the number is missing.
//
// Every word is a key in the document dictionary, like the sheets: Arabic
// written inside a writer is Arabic an English reader cannot have, and the test
// that reads the writers refuses it.
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'arabic_shape.dart';
import 'doc_l10n.dart';
import 'report_fonts.dart';
import 'stair_sheet.dart';

class StairMemo {
  const StairMemo({required this.d, required this.revision, required this.date});

  final StairSheetData d;
  final String revision;
  final String date;

  static String _n(double v) => v.toStringAsFixed(v.abs() >= 100 ? 0 : 1);

  /// One key of the dictionary, in the memo's language.
  static String t(String key) => docTr(DocLang.arabic, key);

  /// One paragraph, shaped before it is written: a letter takes its form from
  /// its neighbours, and the writer would otherwise set the sentence left to
  /// right.
  static pw.Widget ar(ReportFonts f, String text, {double size = 9.5,
      bool bold = false}) => pw.Directionality(
    textDirection: pw.TextDirection.rtl,
    child: pw.Text(
      shapeArabic(text),
      style: pw.TextStyle(
        font: bold ? f.bold : f.arabic,
        fontSize: size,
        lineSpacing: 3,
      ),
    ),
  );

  static pw.Widget heading(ReportFonts f, String key) => pw.Container(
    margin: const pw.EdgeInsets.only(top: 10, bottom: 4),
    child: ar(f, t(key), size: 12, bold: true),
  );

  /// A row of the memo's tables: the item, the value, the unit, and where the
  /// number came from. The number sits in its own cell: a Latin figure inside
  /// an Arabic sentence is a figure that changes sides when the line is set.
  static pw.TableRow row(ReportFonts f, String itemKey, String value,
      String unit, String sourceKey) => pw.TableRow(
    children: [
      for (final (text, align) in [
        (t(itemKey), pw.TextAlign.right),
        (value, pw.TextAlign.center),
        (unit, pw.TextAlign.center),
        (t(sourceKey), pw.TextAlign.right),
      ])
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 2, horizontal: 3),
          child: pw.Directionality(
            textDirection: pw.TextDirection.rtl,
            child: pw.Text(
              shapeArabic(text),
              textAlign: align,
              style: pw.TextStyle(font: f.arabic, fontSize: 8.5),
            ),
          ),
        ),
    ],
  );

  static pw.TableRow head(ReportFonts f) => pw.TableRow(
    decoration: const pw.BoxDecoration(color: PdfColors.grey300),
    children: [
      for (final key in ['memo.col.item', 'memo.col.value', 'memo.col.unit',
        'memo.col.source'])
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 3, horizontal: 3),
          child: pw.Directionality(
            textDirection: pw.TextDirection.rtl,
            child: pw.Text(
              shapeArabic(t(key)),
              style: pw.TextStyle(font: f.bold, fontSize: 9),
            ),
          ),
        ),
    ],
  );

  pw.Document build(ReportFonts f) {
    final doc = pw.Document(title: t('memo.title'));
    final s = d.space;
    final r = d.design;

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(40, 36, 40, 36),
        header: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            ar(f, t('memo.title'), size: 14, bold: true),
            pw.SizedBox(height: 2),
            pw.Row(children: [
              ar(f, t('memo.revision'), size: 9),
              pw.SizedBox(width: 4),
              pw.Text(revision,
                  style: pw.TextStyle(font: f.latin, fontSize: 9)),
              pw.SizedBox(width: 8),
              pw.Text(date, style: pw.TextStyle(font: f.latin, fontSize: 9)),
              pw.SizedBox(width: 8),
              ar(f, t('memo.project'), size: 9),
              pw.SizedBox(width: 4),
              pw.Text(d.project.name,
                  style: pw.TextStyle(font: f.latin, fontSize: 9)),
            ]),
            pw.Divider(),
          ],
        ),
        footer: (context) => pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Row(children: [
              ar(f, t('memo.page'), size: 8),
              pw.SizedBox(width: 4),
              pw.Text('${context.pageNumber} / ${context.pagesCount}',
                  style: pw.TextStyle(font: f.latin, fontSize: 8)),
            ]),
            ar(f, t('memo.footer'), size: 8),
          ],
        ),
        build: (context) => [
          heading(f, 'memo.h1'),
          ar(f, t('memo.p1')),
          pw.SizedBox(height: 6),
          pw.Table(
            columnWidths: const {
              0: pw.FlexColumnWidth(2.2),
              1: pw.FlexColumnWidth(1.4),
              2: pw.FlexColumnWidth(0.9),
              3: pw.FlexColumnWidth(2.4),
            },
            children: [
              head(f),
              row(f, 'memo.storey', _n(d.storeyMm), 'mm', 'memo.src.project'),
              row(f, 'memo.open.available',
                  '${_n(d.spaceInput.openingLengthMm)} × '
                  '${_n(d.spaceInput.openingWidthMm)}', 'mm',
                  'memo.src.project'),
              row(f, 'memo.open.required', '${_n(s.requiredLengthMm)} × '
                  '${_n(s.requiredWidthMm)}', 'mm', 'memo.src.solver'),
              row(f, 'memo.open.verdict',
                  '${(d.spaceInput.openingLengthMm - s.requiredLengthMm)
                      .toStringAsFixed(0)} × '
                  '${(d.spaceInput.openingWidthMm - s.requiredWidthMm)
                      .toStringAsFixed(0)}',
                  'mm',
                  s.fits ? 'memo.src.enough' : 'memo.src.short'),
              row(f, 'memo.width', _n(d.widthMm), 'mm', 'memo.src.project'),
              row(f, 'memo.waist', _n(d.waistMm), 'mm', 'memo.src.assumed'),
              row(f, 'memo.cover', _n(d.coverMm), 'mm', 'memo.src.assumed'),
              row(f, 'memo.fcu', 'C${_n(d.input.fcu ?? 30)}', 'MPa',
                  'memo.src.assumed'),
              row(f, 'memo.fy', 'B${_n(d.input.fy ?? 420)}', 'MPa',
                  'memo.src.assumed'),
              row(f, 'memo.live', _n(d.input.liveKnm2), 'kN/m2',
                  'memo.src.assumed'),
              row(f, 'memo.finishes', _n(d.input.finishesKnm2), 'kN/m2',
                  'memo.src.assumed'),
            ],
          ),

          heading(f, 'memo.h2'),
          pw.Table(
            columnWidths: const {
              0: pw.FlexColumnWidth(2.2),
              1: pw.FlexColumnWidth(1.4),
              2: pw.FlexColumnWidth(0.9),
              3: pw.FlexColumnWidth(2.4),
            },
            children: [
              head(f),
              row(f, 'memo.risers', '${s.risersTotal}', '-', 'memo.src.height'),
              row(f, 'memo.split', s.risersPerFlight.join(' + '), '-',
                  'memo.src.flights'),
              row(f, 'memo.riser', _n(s.riserMm), 'mm', 'memo.src.height'),
              row(f, 'memo.tread', _n(s.treadMm), 'mm', 'memo.src.comfort'),
              row(f, 'memo.comfort', _n(s.comfortMm), 'mm', 'memo.src.comfort'),
              row(f, 'memo.goings', '${s.goingsPerFlight}', '-',
                  'memo.src.risersMinusOne'),
              row(f, 'memo.run', _n(d.runMm), 'mm', 'memo.src.goings'),
              row(f, 'memo.landing', _n(d.landingMm), 'mm', 'memo.src.landing'),
              row(f, 'memo.opening', _n(s.requiredLengthMm), 'mm',
                  'memo.src.runPlusLanding'),
              row(f, 'memo.overall', _n(d.overallWidthMm), 'mm',
                  'memo.src.flightsPlusGap'),
              row(f, 'memo.slope', s.slopeDeg.toStringAsFixed(2), 'deg',
                  'memo.src.slope'),
              row(f, 'memo.headroom', _n(s.headroomMm), 'mm',
                  'memo.src.headroom'),
            ],
          ),
          ar(f, t('memo.p2')),

          heading(f, 'memo.h3'),
          pw.Table(
            columnWidths: const {
              0: pw.FlexColumnWidth(2.2),
              1: pw.FlexColumnWidth(1.4),
              2: pw.FlexColumnWidth(0.9),
              3: pw.FlexColumnWidth(2.4),
            },
            children: [
              head(f),
              row(f, 'memo.selfweight', r.selfWeightKnm2.toStringAsFixed(2),
                  'kN/m2', 'memo.src.equivalent'),
              row(f, 'memo.dead', r.deadKnm2.toStringAsFixed(2), 'kN/m2',
                  'memo.src.selfPlusFinishes'),
              row(f, 'memo.factored', r.factoredKnm2.toStringAsFixed(2),
                  'kN/m2', 'memo.src.factors'),
              row(f, 'memo.span', r.spanM.toStringAsFixed(2), 'm',
                  'memo.src.span'),
              row(f, 'memo.moment', r.momentKnmPerM.toStringAsFixed(2),
                  'kN.m/m', 'memo.src.simple'),
              row(f, 'memo.depth', _n(r.effectiveDepthMm), 'mm',
                  'memo.src.depth'),
              row(f, 'memo.as', _n(r.asRequired), 'mm2/m', 'memo.src.section'),
              row(f, 'memo.asmin', _n(r.asMinPerMetreMm2), 'mm2/m',
                  'memo.src.minClause'),
              row(f, 'memo.asprov', _n(r.asProvided), 'mm2/m',
                  'memo.src.barSpacing'),
              row(f, 'memo.spacing', _n(r.spacingMm), 'mm', 'memo.src.area'),
              row(f, 'memo.distribution', _n(r.distribution), 'mm2/m',
                  'memo.src.distribution'),
            ],
          ),

          heading(f, 'memo.h4'),
          ar(f, t('memo.p3')),
          pw.SizedBox(height: 4),
          pw.Table(
            columnWidths: const {
              0: pw.FlexColumnWidth(2.4),
              1: pw.FlexColumnWidth(1.0),
              2: pw.FlexColumnWidth(1.0),
              3: pw.FlexColumnWidth(2.2),
            },
            children: [
              head(f),
              row(f, 'memo.cl.minThickness', '6-2-1-3-2', 'p.6-7',
                  'memo.src.readOnPaper'),
              row(f, 'memo.cl.section', '6-2-1-3', 'p.6-7',
                  'memo.src.readOnPaper'),
              for (final key in [
                'memo.cl.minSteel',
                'memo.cl.shear',
                'memo.cl.cover',
                'memo.cl.development',
                'memo.cl.laps',
                'memo.cl.bends',
                'memo.cl.deflection',
                'memo.cl.loads',
                'memo.cl.seismicDetail',
              ])
                row(f, key, '-', '-', 'memo.src.pending'),
            ],
          ),
        ],
      ),
    );
    return doc;
  }
}
