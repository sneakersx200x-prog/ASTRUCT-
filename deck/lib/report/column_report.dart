import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'identity.dart';
import '../engine/design/column/circular_column.dart';
import '../engine/design/column/column_engine.dart';
import '../engine/design/column/effective_length.dart';
import '../engine/results/pending_clauses.dart';
import '../engine/input/project/project.dart';
import '../engine/input/tools/bar_schedule.dart';
import '../painters/column_section_geometry.dart';
import '../painters/column_section_painter.dart';
import 'doc_digits.dart';
import 'doc_l10n.dart';
import 'drawing_palette.dart';
import 'report_fonts.dart';
import 'report_shell.dart';
import 'sheet_drawing_page.dart';

/// The room the section takes on the sheet: it is a drawing, so it is drawn at
/// the height the sheet gives it up to 150 mm of paper, never a 46 mm picture
/// in the corner of an empty A3.
const double _columnSectionMaxHeight = 150 / 25.4 * 72;
const double _columnSectionMinHeight = 60 / 25.4 * 72;

/// The height the section is drawn for, in points: the sheet's room, capped,
/// and never below the size the numbers on it need.
double _columnSectionDrawnHeight(double room) {
  final double want =
      room < _columnSectionMaxHeight ? room : _columnSectionMaxHeight;
  return want < _columnSectionMinHeight ? _columnSectionMinHeight : want;
}

/// The section as the page draws it: the marks its own geometry builds, drawn
/// by the one drawing backend, so a bar is in the same place on the page as in
/// the picture and the numbers print at paper size whatever the room is.
pw.Widget _sectionWidget({
  required ReportFonts f,
  required double height,
  required double bMm,
  required double hMm,
  required int barCount,
  required double coverMm,
  required double barDiaMm,
  required double tieDiaMm,
  ColumnShape shape = ColumnShape.rectangular,
}) {
  final double heightMm = _columnSectionDrawnHeight(height) / ptPerMm;
  final double widthMm = ColumnSectionGeometry.widthMmFor(
    paperH: heightMm,
    bMm: bMm,
    hMm: hMm,
    shape: shape,
  );
  final ColumnSectionGeometry g = ColumnSectionGeometry.build(
    paperW: widthMm,
    paperH: heightMm,
    bMm: bMm,
    hMm: hMm,
    barCount: barCount,
    coverMm: coverMm,
    barDiaMm: barDiaMm,
    tieDiaMm: tieDiaMm,
    shape: shape,
  );
  return sheetDrawing(
    marks: g.marks,
    labels: g.labels,
    fonts: f,
    widthMm: widthMm,
    heightMm: heightMm,
    // The tie is a link: the sheet's own legend says a link is blue, and a
    // drawing whose colours the legend does not explain asks the reader to
    // guess.
    ink: const <SheetInk, PdfColor>{SheetInk.thin: DrawingPalette.links},
  );
}

/// One column as a sheet: the load it carries, the section that came out of the
/// sizing loop, the steel, the ties, and the two capacity checks - every number
/// a field of the engine's own group result.
///
/// The sheet exists because a column could be designed and not reported: the
/// engine sizes a group and nothing put it on paper. The rows are built by
/// [rows] rather than inside the page, so a test can hold every printed number
/// against the group it came from without reading a PDF.
/// The line the sheet carries about the buckling length, and the assumption
/// under it.
///
/// A base end at alpha 10 is p.6-45, ب read the safe way - the foundation is
/// not designed for moment - and an engineer comparing this sheet with a hand
/// calculation has to see it. The line is built from the group's own alphas, so
/// a sheet that says "pinned limit" over a computed 0.80 is a test failure, not
/// a footnote.
String effectiveLengthLine(String lang, ColumnGroupResult group) {
  final double? top = group.alphaTop;
  final double? bottom = group.alphaBottom;
  // What actually entered the design, whichever route produced it.
  final String used = group.designedLengthRatio == null
      ? ''
      : ' · ${group.lengthSource ?? ''} · H_o = '
            '${group.clearHeightM.toStringAsFixed(2)} m, H_e/H_o = '
            '${group.designedLengthRatio!.toStringAsFixed(2)}, H_e = '
            '${(group.designedLengthRatio! * group.clearHeightM)
                .toStringAsFixed(2)} m';
  if (top == null || bottom == null) {
    return docTr(lang, 'from the tables (no alpha stated)') + used;
  }
  final double pinned = kAlphaBaseNotDesignedForMoment;
  if (top == pinned && bottom == pinned) {
    return docTr(
      lang,
      'alpha = 10 at both ends: neither end is designed for moment, so the '
      // The printed sub-item letter is transliterated: Arabic in a writer is
      // the dictionary's job, and a clause address is a reference, not prose.
      'buckling length takes the pinned limit of p.6-45(b)',
    ) + used;
  }
  if (bottom == pinned) {
    return docTr(
      lang,
      'alpha ${top.toStringAsFixed(2)} at the top, 10 at the base: the '
      'foundation is not designed for moment (p.6-45(b))',
    ) + used;
  }
  if (top == pinned) {
    return docTr(
      lang,
      'alpha 10 at the top, ${bottom.toStringAsFixed(2)} at the base',
    ) + used;
  }
  return docTr(
    lang,
    'alpha ${top.toStringAsFixed(2)} at the top and '
    '${bottom.toStringAsFixed(2)} at the base, from the members meeting each '
    'joint (Eq 6-35)',
  ) + used;
}

class ColumnSheet {
  const ColumnSheet._();

  /// The numbers on the sheet, as (label, value, unit, note, tag). Each value is
  /// read from [group]; none is typed here.
  static List<(String, String, String, String, String)> rows(
    ColumnGroupResult group, [
    String lang = 'en',
  ]) =>
      <(String, String, String, String, String)>[
        (
          'Axial load  Pu',
          group.puKN.toStringAsFixed(1),
          'kN',
          'on the group, from the frame',
          'DESIGN',
        ),
        (
          'Magnified axial  Pd',
          group.pdKN.toStringAsFixed(1),
          'kN',
          'raised for slenderness and eccentricity',
          'DESIGN',
        ),
        (
          'Axial capacity  P cap',
          group.pCapKN.toStringAsFixed(1),
          'kN',
          'at the section designed',
          group.pCapKN >= group.pdKN ? 'PASS' : 'FAIL',
        ),
        (
          'Axial utilisation',
          group.axialUtil.toStringAsFixed(3),
          '-',
          'Pd / P cap',
          group.axialUtil <= 1 ? 'PASS' : 'FAIL',
        ),
        (
          'Design moment  Mx',
          group.mdXKNm.toStringAsFixed(1),
          'kN·m',
          'about the strong axis',
          'DESIGN',
        ),
        (
          'Design moment  My',
          group.mdYKNm.toStringAsFixed(1),
          'kN·m',
          'about the weak axis',
          'DESIGN',
        ),
        (
          'Moment capacity  Mx / My',
          '${group.mCapXKNm.toStringAsFixed(1)} / '
              '${group.mCapYKNm.toStringAsFixed(1)}',
          'kN·m',
          'biaxial, from the section designed',
          group.bendingUtil <= 1 ? 'PASS' : 'FAIL',
        ),
        (
          'Slenderness  λ',
          '${group.lambda.toStringAsFixed(2)} / '
              '${group.slenderness.allowedLimit.toStringAsFixed(0)}',
          '-',
          // The state is an engine word - short, slender, refused - and it
          // printed on an Arabic sheet as `slender` because it was taken from
          // the enum's name and never asked the dictionary.
          docTr(lang, group.slenderness.state.name),
          group.slenderness.refused ? 'FAIL' : 'PASS',
        ),
        (
          'Steel provided  As',
          group.asProvidedMm2.toStringAsFixed(0),
          'mm²',
          'minimum ${group.asMinMm2.toStringAsFixed(0)} mm²',
          'DESIGN',
        ),
        (
          'Steel ratio  μ',
          '${group.steelPct.toStringAsFixed(2)} / '
              '${group.steelMaxPct.toStringAsFixed(2)}',
          '%',
          'ECP 203-2025 cl. 6-4-7-b, by the column\'s position',
          group.steelOverMax ? 'FAIL' : 'PASS',
        ),
        (
          'Bars',
          '${group.barCount} Ø${group.barDiaMm.round()}',
          'mm',
          '${group.barsPerFaceB} on the b face, '
              '${group.barsPerFaceH} on the h face',
          'DESIGN',
        ),
        (
          'Ties',
          // The call as the plan draws it: the confined length in brackets, the
          // rest of the column after the slash. Spelled out in a sentence it
          // wrapped in the value cell and left "m, then @200" alone on a second
          // line - a reader takes 800 m from that, not 800 mm.
          'Ø${group.stirrupDiaMm.round()}@${group.stirrupEndMm.round()} '
              '(${group.confineLengthMm.round()})'
              '${group.stirrupEndMm == group.stirrupMidMm ? '' : '/@${group.stirrupMidMm.round()}'}',
          'mm',
          group.stirrupEndMm == group.stirrupMidMm
              ? 'one spacing over the whole column'
              // One literal, not three: the dictionary holds the whole note
              // with its number cut out, and three pieces are three sentences
              // no dictionary can answer.
              // ignore: lines_longer_than_80_chars
              : 'the tight spacing runs from the joint face for ${group.confineLengthMm.round()} mm; the rest of the column is at the wider one',
          'DESIGN',
        ),
      ];

  /// The rows of [rows] that are a bar, by label: the shape, the diameter and
  /// the count that decides whether the row draws at all.
  ///
  /// One bar per row, and every row that is a bar is here: a shape drawn twice
  /// in a row, or two rows sharing one drawing, both come from a second place
  /// deciding what a bar is.
  static Map<String, (ScheduleShape, double, int)> barRows(
    ColumnGroupResult group,
  ) =>
      <String, (ScheduleShape, double, int)>{
        'Bars': (ScheduleShape.straight, group.barDiaMm, group.barCount),
        'Ties': (
          ScheduleShape.closedLink,
          group.stirrupDiaMm,
          group.stirrupDiaMm > 0 ? 1 : 0,
        ),
      };

  /// What the sheet must say when a check did not pass, in one sentence, or
  /// null when every check passed. A sheet that prints bars without saying a
  /// check failed is a sheet that lies to the man who builds it.
  static String? verdict(ColumnGroupResult group, [String lang = 'en']) {
    final List<String> failed = <String>[];
    if (group.pCapKN < group.pdKN) {
      failed.add(docTr(lang, 'the axial capacity is under Pd'));
    }
    if (group.axialUtil > 1) {
      failed.add(docTr(lang, 'the axial utilisation is over 1'));
    }
    if (group.bendingUtil > 1) {
      failed.add(docTr(lang, 'the biaxial moment is over capacity'));
    }
    if (group.slenderness.refused) {
      failed.add(docTr(lang, 'the slenderness ratio is over its cap and the '
          'column is refused'));
    }
    if (group.steelOverMax) {
      failed.add(docTr(lang, 'the steel ratio is over its ceiling'));
    }
    if (!group.publishedCarriesDemand) {
      failed.add(docTr(lang, 'the published size does not carry its own demand'));
    }
    if (!group.settled) failed.add(docTr(lang, 'the sizing loop did not settle'));
    if (failed.isEmpty) return null;
    // The list is the sheet's words already, so it goes in as an argument and
    // not as a second translation: a sentence assembled from translated parts
    // and then looked up whole is a sentence the dictionary never holds.
    return docTrf(
      lang,
      'NOT A DESIGN: {0}. The numbers above are what the engine reached; the '
      'sheet is printed so the refusal can be read, not so the column can be '
      'built from it.',
      // A full stop, not a semicolon: the Arabic face carries no Latin
      // semicolon and a writer beside the dictionary carries no Arabic of its
      // own, so the mark that separates the clauses is the one both faces have.
      <String>[failed.join('. ')],
    );
  }

  /// Why no section is drawn, or null when there is one to draw.
  static String? sizeRefusal(ColumnGroupResult group, [String lang = 'en']) =>
      group.bMm <= 0 || group.hMm <= 0 || group.barCount <= 0
          ? docTr(lang, 'NO SECTION: the column has no size or no bars, so the '
              'sheet has no section to draw. Enter the section on the card and '
              'print again.')
          : null;

  /// One language out of an engine label that carries two.
  ///
  /// The card shows both halves ('داخلي | interior'), and a sheet is set in
  /// one language. Printed whole, the Latin half sits inside an Arabic run and
  /// the writer embeds it right to left: the sheet said `roiretni` for
  /// `interior`, which reads as a number followed by a word that is not a word.
  /// The sheet takes its own half and the card keeps both.
  static String _inSheetLanguage(String lang, String label) {
    final List<String> halves = label.split('|');
    if (halves.length != 2) return label;
    final String first = halves[0].trim();
    final String second = halves[1].trim();
    final bool firstIsArabic = RegExp(r'[\u0600-\u06FF]').hasMatch(first);
    return firstIsArabic == DocLang.isArabic(lang) ? first : second;
  }

  /// The page, from the shell every sheet shares.
  static pw.Page page({
    required ReportFonts f,
    required String lang,
    required Project project,
    required ColumnGroupResult group,
    required double coverMm,
    String member = 'Column',
    String revision = 'A',
    DateTime? date,
    bool isDemo = false,
    int sheetNumber = 1,
    int sheetCount = 1,
  }) {
    return ReportShell.page(
      f: f,
      lang: lang,
      member: docTr(lang, member),
      subtitle: docTr(lang, 'ECP 203-2025 · reinforced concrete column · one group'),
      projectName: project.name,
      revision: revision,
      date: date ?? DateTime.now(),
      isDemo: isDemo,
      meta: <(String, String)>[
        (
          'Section',
          '${group.bMm.round()} × ${group.hMm.round()} mm',
        ),
        ('Group', '${group.code} · ${group.groupHeightM.toStringAsFixed(2)} m'),
        ('Cover', '${docNumber(lang, coverMm.toStringAsFixed(0))} mm'),
        ('Position', _inSheetLanguage(lang, group.type.label)),
        ('Bars', '${group.barCount} Ø${group.barDiaMm.round()}'),
        // The assumption on the buckling length, on the sheet. A base end at
        // alpha 10 is p.6-45, ب read the safe way, and the engineer comparing
        // this sheet with a hand calculation has to see it.
        ('Effective length', effectiveLengthLine(lang, group)),
        // The debt, where a reader of the sheet can see it. A clause the code
        // cites and nobody has verified against the 2025 print is a number this
        // sheet carries on trust, and the count is the only thing that makes a
        // reader ask which ones.
        (
          'Clauses not verified',
          docTr(
            lang,
            '${kPendingClauses.length} clauses this app cites are not yet '
            'verified against the 2025 print; each carries an asterisk where '
            'it appears',
          ),
        ),
      ],
      drawing: (double height) => pw.Center(
        child: pw.Column(
          mainAxisSize: pw.MainAxisSize.min,
          children: <pw.Widget>[
            if (sizeRefusal(group, lang) != null)
              // The refusal is a sentence now, not a code. Set as one Text it
              // ran off the sheet in a single line on an Arabic page: the
              // writer wraps left to right, so an Arabic paragraph is wrapped
              // before it reaches the writer.
              pw.LayoutBuilder(
                builder: (pw.Context ctx, pw.BoxConstraints? c) =>
                    ReportShell.paragraph(
                  ctx,
                  lang,
                  sizeRefusal(group, lang)!,
                  pw.TextStyle(
                    font: ReportShell.isArabic(lang) ? f.arabic : f.latin,
                    fontSize: 9,
                    color: PdfColors.black,
                  ),
                  maxWidth: c?.maxWidth ?? ReportShell.pageWidth,
                ),
              )
            else
            _sectionWidget(
              f: f,
              height: height,
              bMm: group.bMm,
              hMm: group.hMm,
              barCount: group.barCount,
              coverMm: coverMm,
              barDiaMm: group.barDiaMm,
              tieDiaMm: group.stirrupDiaMm,
            ),
            pw.SizedBox(height: 6),
            // The bar call in the sheet's own text, from the same function the
            // painter uses: the drawing and the page cannot disagree.
            pw.Text(
              ColumnSectionPainter.barCallFor(
                barCount: group.barCount,
                barDiaMm: group.barDiaMm,
                tieDiaMm: group.stirrupDiaMm,
                tieEndMm: group.stirrupEndMm,
                tieMidMm: group.stirrupMidMm,
                confineLengthMm: group.confineLengthMm,
              ),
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
        ReportShell.section(f, lang, 'AXIAL', <pw.Widget>[
          for (final r in rows(group, lang).take(4))
            ReportShell.row(
              f,
              lang,
              r.$1,
              docNumber(lang, r.$2),
              r.$3,
              r.$4,
              r.$5,
            ),
        ]),
        ReportShell.section(f, lang, 'BENDING AND SLENDERNESS', <pw.Widget>[
          for (final r in rows(group, lang).skip(4).take(4))
            ReportShell.row(
              f,
              lang,
              r.$1,
              docNumber(lang, r.$2),
              r.$3,
              r.$4,
              r.$5,
            ),
        ]),
        // The two steel rows are the only rows on this sheet that are a bar,
        // so they are the only ones that draw one: the bars themselves, and
        // the tie that holds them. Each carries its shape and its weight per
        // metre together, and its own diameter - a 25 mm bar and a 10 mm tie
        // never share a drawing.
        // The steel section draws a shape only on the rows that are a bar: the
        // bars themselves and the tie that holds them, found by their label.
        //
        // Not by position. An index said row 8 and row 9, and row 8 is the steel
        // area - a square millimetre count, not a bar - so the sheet drew a 16 mm
        // bar beside an area and left the ties undrawn. A row is a bar because it
        // says it is, and a test holds that the two that draw are exactly those
        // two and no others.
        // The steel section draws a shape only on the rows that are a bar: the
        // bars themselves and the tie that holds them, found by their label.
        //
        // Not by position. An index said row 8 and row 9, and row 8 is the steel
        // area - a square millimetre count, not a bar - so the sheet drew a 16 mm
        // bar beside an area and left the ties undrawn. [barRows] is the one
        // place that says which row is which bar, and a test holds it.
        ReportShell.section(f, lang, 'STEEL', <pw.Widget>[
          for (final (String, String, String, String, String) r
              in rows(group, lang).skip(8))
            if (barRows(group)[r.$1]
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
        if (verdict(group, lang) != null)
          pw.Container(
            margin: const pw.EdgeInsets.only(top: 8),
            padding: const pw.EdgeInsets.all(6),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(width: 0.8, color: PdfColors.black),
            ),
            child: pw.LayoutBuilder(
              builder: (pw.Context ctx, pw.BoxConstraints? c) =>
                  ReportShell.paragraph(
                ctx,
                lang,
                verdict(group, lang)!,
                pw.TextStyle(
                  font: ReportShell.isArabic(lang) ? f.arabic : f.latin,
                  fontSize: 8,
                  color: PdfColors.black,
                ),
                maxWidth: c?.maxWidth ?? ReportShell.pageWidth,
              ),
            ),
          ),
      ],
      note: docTr(
        lang,
        'Every number on this sheet is a field of the column design: the load '
        'and the moments from the frame, the section from the sizing loop, the '
        'steel and the ties from the engine. Nothing here is typed in by the '
        'report.',
      ),
      documentTitle: docTr(lang, member),
      minDrawingHeight: sizeRefusal(group, lang) == null ? 150 : 0,
      sheetNumber: sheetNumber,
      sheetCount: sheetCount,
    );
  }

  /// The circular column's rows: the same sheet, on the round engine's numbers,
  /// and every check it ran printed with its own state - including the ones
  /// that came back `not computed`, because a check that was never compared is
  /// not a check that passed.
  static List<(String, String, String, String, String)> circularRows(
    CircularColumnResult result,
    CircularColumnInput input,
  ) =>
      <(String, String, String, String, String)>[
        (
          'Diameter  D',
          input.diameterMm.toStringAsFixed(0),
          'mm',
          'circular section',
          'DESIGN',
        ),
        (
          'Bars',
          '${input.bars} Ø${input.barDiaMm.round()}',
          'mm',
          'round the tie',
          'DESIGN',
        ),
        (
          'Ties',
          'Ø${input.linkDiaMm.round()}@${input.linkSpacingMm.round()}',
          'mm',
          'from the circular engine',
          'DESIGN',
        ),
        (
          'Demand moment  M',
          result.demandKnm.toStringAsFixed(1),
          'kN·m',
          'sqrt(Mx² + My²)',
          'ARITHMETIC ONLY',
        ),
        (
          'Moment capacity',
          result.capacityKnm?.toStringAsFixed(1) ??
              'not computed (no neutral axis at this axial)',
          'kN·m',
          result.capacityKnm == null
              ? 'no neutral axis was found at this axial'
              : 'at the demand\'s own direction',
          result.capacityKnm == null
              ? 'NOT COMPUTED'
              : (result.capacityKnm! >= result.demandKnm ? 'PASS' : 'FAIL'),
        ),
        (
          'Steel ratio  μ',
          (result.steelRatio * 100).toStringAsFixed(2),
          '%',
          'of the gross area',
          'DESIGN',
        ),
        (
          'Slenderness  λ',
          result.slenderness == null
              ? 'not computed (the clear height is not entered)'
              : '${result.slenderness!.toStringAsFixed(2)} / '
                  '${result.slendernessLimit?.toStringAsFixed(0) ?? '?'}'
                  '${result.slendernessLimit == null ? ' (limit not computed: bracing not stated)' : ''}',
          '-',
          result.slendernessLimit == null
              ? 'the bracing was never stated, so there is no limit'
              : 'clear height over the diameter',
          result.slenderness == null || result.slendernessLimit == null
              ? 'NOT COMPUTED'
              : (result.slenderness! <= result.slendernessLimit!
                  ? 'PASS'
                  : 'FAIL'),
        ),
        for (final CircularCheck c in result.checks)
          (
            'Check: ${c.name}',
            c.value == null
                ? 'not computed (${c.state.label})'
                : c.value!.toStringAsFixed(2),
            c.limit == null ? '-' : c.limit!.toStringAsFixed(2),
            c.note,
            switch (c.state) {
              CircularState.pass => 'PASS',
              CircularState.fail => 'FAIL',
              CircularState.review => 'REVIEW',
              CircularState.notComputed => 'NOT COMPUTED',
              CircularState.notApplicable => 'N/A',
            },
          ),
      ];

  /// The circular column's sheet.
  static Future<Uint8List> circularPdf({
    required String lang,
    required Project project,
    required CircularColumnResult result,
    required CircularColumnInput input,
    String member = 'Column',
    String revision = 'A',
    DateTime? date,
    bool isDemo = false,
  }) async {
    final ReportFonts f = await ReportFonts.load();
    final List<(String, String, String, String, String)> rows =
        circularRows(result, input);
    final int split = math.min(4, rows.length);
    final pw.Document doc = pw.Document(
      title: '$member — ${project.name}',
      author: kAppName,
      creator: kAppName,
      producer: kAppName,
    );
    doc.addPage(ReportShell.page(
      f: f,
      lang: lang,
      member: docTr(lang, member),
      subtitle: docTr(lang, 'ECP 203-2025 · circular reinforced concrete column'),
      projectName: project.name,
      revision: revision,
      date: date ?? DateTime.now(),
      isDemo: isDemo,
      meta: <(String, String)>[
        ('Section', 'Ø${input.diameterMm.round()} mm'),
        ('Cover', '${docNumber(lang, input.coverMm.toStringAsFixed(0))} mm'),
        ('Bars', '${input.bars} Ø${input.barDiaMm.round()}'),
        ('Height', '${docNumber(lang, input.clearHeightMm.toStringAsFixed(2))} m'),
        ('Pu', '${docNumber(lang, input.puKn.toStringAsFixed(1))} kN'),
      ],
      drawing: (double height) => pw.Center(
        child: pw.Column(
          mainAxisSize: pw.MainAxisSize.min,
          children: <pw.Widget>[
            if (input.diameterMm <= 0 || input.bars <= 0)
              pw.Text(
                docTr(lang, 'NO SECTION: the diameter or the bars are not '
                    'entered, so the sheet has no section to draw.'),
                style: pw.TextStyle(
                    font: f.latin, fontSize: 9, color: PdfColors.black),
              )
            else
              _sectionWidget(
                f: f,
                height: height,
                bMm: input.diameterMm,
                hMm: input.diameterMm,
                barCount: input.bars,
                coverMm: input.coverMm,
                barDiaMm: input.barDiaMm,
                tieDiaMm: input.linkDiaMm,
                shape: ColumnShape.circular,
              ),
            pw.SizedBox(height: 6),
            pw.Text(
              ColumnSectionPainter.barCallFor(
                barCount: input.bars,
                barDiaMm: input.barDiaMm,
                tieDiaMm: input.linkDiaMm,
                tieEndMm: input.linkSpacingMm,
              ),
              style:
                  pw.TextStyle(font: f.latin, fontSize: 8, color: PdfColors.black),
            ),
          ],
        ),
      ),
      flow: <pw.Widget>[
        ReportShell.section(f, lang, 'SECTION AND LOAD', <pw.Widget>[
          for (final r in rows.take(split))
            ReportShell.row(
                f, lang, r.$1, docNumber(lang, r.$2), r.$3, r.$4, r.$5),
        ]),
        ReportShell.section(f, lang, 'CHECKS', <pw.Widget>[
          for (final r in rows.skip(split))
            ReportShell.row(
                f, lang, r.$1, docNumber(lang, r.$2), r.$3, r.$4, r.$5),
        ]),
      ],
      note: docTr(
        lang,
        'Every number on this sheet is a field of the circular column design. '
        'A check that was never compared is printed as not computed, and no '
        'number stands in its place.',
      ),
      documentTitle: docTr(lang, member),
      minDrawingHeight: input.diameterMm > 0 && input.bars > 0 ? 150 : 0,
    ));
    return doc.save();
  }

  /// The sheet as bytes, for a caller that wants one column on its own.
  static Future<Uint8List> pdf({
    required String lang,
    required Project project,
    required ColumnGroupResult group,
    required double coverMm,
    String member = 'Column',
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
    doc.addPage(page(
      f: f,
      lang: lang,
      project: project,
      group: group,
      coverMm: coverMm,
      member: member,
      revision: revision,
      date: date,
      isDemo: isDemo,
    ));
    return doc.save();
  }
}
