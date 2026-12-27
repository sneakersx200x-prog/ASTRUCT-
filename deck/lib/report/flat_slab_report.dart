/// The flat slab's sheet: what the method was allowed to do, what it produced,
/// what the column carries, and how the bars are set out.
///
/// The page is written from [FlatSlabResult] and nothing else: every number is a
/// [Check] the engine made, printed with the clause it rests on, and a row that
/// was not computed is printed as not computed rather than left out. A sheet that
/// leaves out the row it could not compute is a sheet that reads as complete.
///
/// The state on the page is the same rule the screen uses: while the project
/// still holds the app's own default values, the design has not run, so the page
/// says NOT COMPUTED - not FAIL. FAIL means the arithmetic ran and came out over
/// a limit, and saying it about numbers the engineer never gave is a lie about
/// his building.
library;

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../engine/design/slab/flat_slab.dart';
import '../engine/input/project/project.dart';
import '../engine/results/check.dart';
import 'doc_l10n.dart';
import 'report_fonts.dart';
import 'report_shell.dart';

class FlatSlabReport {
  FlatSlabReport({
    required this.lang,
    required this.project,
    required this.input,
    required this.result,
    this.member = 'Flat slab panel',
    this.revision = 'A',
    this.isDemo = false,
    this.date,
    this.sheetNumber = 1,
    this.sheetCount = 2,
    this.defaultFields = 0,
  });

  final String lang;
  final Project project;
  final FlatSlabInput input;
  final FlatSlabResult result;
  final String member;
  final String revision;
  final bool isDemo;
  final DateTime? date;
  final int sheetNumber;
  final int sheetCount;

  /// How many fields still hold the app's own suggested value. The sheet says
  /// what the screen says: a page of defaults is not a design.
  final int defaultFields;

  String get projectName => project.name;

  String _f(double? v, [int d = 0]) =>
      v == null ? '-' : v.toStringAsFixed(d);

  /// The state the page carries, in the same order the screen uses.
  String get stateWord {
    if (defaultFields > 0) return docTr(lang, 'NOT COMPUTED');
    if (result.checks.any((c) => c.verdict == CheckVerdict.fail)) {
      return docTr(lang, 'FAIL');
    }
    if (result.checks.any((c) => c.verdict == CheckVerdict.notComputed)) {
      return docTr(lang, 'NOT COMPUTED');
    }
    return docTr(lang, 'PASS');
  }

  /// Whether the page may leave the office as an issued drawing. It may not
  /// while a number it needs is missing or a check failed: a sheet a builder
  /// prices from has to say so on itself, not in a covering message.
  bool get forIssue =>
      defaultFields == 0 &&
      !result.checks.any(
        (c) =>
            c.verdict == CheckVerdict.notComputed ||
            c.verdict == CheckVerdict.fail,
      );

  String get stateNote {
    final body = _stateBody;
    return forIssue
        ? body
        : '${docTr(lang, 'NOT FOR ISSUE')} \u00b7 $body';
  }

  String get _stateBody {
    if (defaultFields > 0) {
      return docTrf(
        lang,
        '{0} fields still hold the app\'s own default values, so no design has '
        'run on this panel: the numbers below are the app\'s suggestions and not '
        'the engineer\'s',
        ['$defaultFields'],
      );
    }
    final missing = result.checks
        .where((c) => c.verdict == CheckVerdict.notComputed)
        .map((c) => c.nameEn)
        .toList();
    if (missing.isEmpty) {
      return docTr(lang, 'every row was computed and compared');
    }
    return docTrf(
      lang,
      'not computed: {0}',
      [missing.join(', ')],
    );
  }

  /// One row of the sheet: the label, the number, its unit, and where it came
  /// from. A row with no number prints an em dash and carries no unit, because
  /// "not computed kN" reads as an answer in kilonewtons.
  pw.Widget _row(ReportFonts f, Check c, {String? unit}) {
    final v = c.value;
    final u = v == null ? '' : (unit ?? c.unit);
    // The sheet prints the note's first sentence. The engine keeps the whole
    // paragraph, but a row four lines deep pushes the drawing off the page, and
    // a sheet that hides its drawing to print a note has its priorities wrong.
    final note = c.note();
    final stop = note.indexOf('. ', 40);
    final source = note.length > 130
        ? '${note.substring(0, stop > 0 ? stop + 1 : 130)}'
        : note;
    return ReportShell.row(
      f,
      lang,
      c.nameEn,
      v == null ? '\u2014' : _f(v, v.abs() < 10 ? 2 : 0),
      u,
      source,
      c.verdict.en,
    );
  }

  pw.Page page(ReportFonts f) {
    final conditions =
        result.checks.where((c) => c.id.startsWith('condition')).toList();
    // The column strip's width is stated on the strip-width row's own note; as
    // its own row it costs two lines of the sheet and repeats it.
    final numbers = result.checks
        .where((c) => c.qualitative && c.id != 'column-strip')
        .toList();
    final punching =
        result.checks.where((c) => c.id == 'punching').toList();

    final flow = <pw.Widget>[
      ReportShell.heading(f, lang, 'THE METHOD AND ITS CONDITIONS'),
      pw.SizedBox(height: 2),
      for (final c in conditions) _row(f, c),
      pw.SizedBox(height: 8),
      ReportShell.heading(f, lang, 'THE NUMBERS'),
      pw.SizedBox(height: 2),
      for (final c in numbers) _row(f, c),
      pw.SizedBox(height: 8),
      if (punching.isNotEmpty) ...[
        ReportShell.heading(f, lang, 'PUNCHING'),
        pw.SizedBox(height: 2),
        // The engine's note is a paragraph; on a sheet the row carries the
        // comparison and the sentence that says whose number it is.
        ReportShell.row(
          f,
          lang,
          punching.first.nameEn,
          punching.first.value == null
              ? '\u2014'
              : _f(punching.first.value!),
          punching.first.value == null ? '' : 'kN',
          'capacity ${_f(punching.first.limit)} kN \u00b7 the app\'s own '
              'demand over the column\'s share of the panel',
          punching.first.verdict.en,
        ),
        pw.SizedBox(height: 8),
      ],
      // The bars are on the second sheet, where a fixer reads them: one sheet
      // that carries the method and the steel at once overflows, and the shell
      // refuses to print a page it had to squeeze.
    ];

    return ReportShell.page(
      f: f,
      lang: lang,
      member: member,
      subtitle: docTrf(
        lang,
        'ECP 203-2025 \u00b7 flat slab \u00b7 the empirical method 6-2-5-5 \u00b7 '
            '{0} mm, fcu {1}, fy {2}',
        [_f(input.thicknessMm), _f(input.fcu), _f(input.fy)],
      ),
      projectName: projectName,
      revision: revision,
      date: date ?? DateTime.now(),
      isDemo: isDemo,
      meta: [
        (docTr(lang, 'State'), stateWord),
        (docTr(lang, 'Spans'), '${_f(input.spanXM, 2)} x '
            '${_f(input.spanYM, 2)} m'),
        (docTr(lang, 'Column'), '${_f(input.columnXmm)} x '
            '${_f(input.columnYmm)} mm'),
        (docTr(lang, 'Panel'), input.edge.label),
      ],
      flow: flow,
      drawing: (height) => _FlatSlabSection(
        f: f,
        lang: lang,
        input: input,
        result: result,
      ).build(height),
      note: stateNote,
      documentTitle: '$member \u2014 $projectName',
      sheetNumber: sheetNumber,
      sheetCount: sheetCount,
      minDrawingHeight: 150,
    );
  }

  /// The second sheet: the bars, in the terms a fixer sets them out in.
  pw.Page detailingPage(ReportFonts f) {
    final top = result.steel
        .where((s) => s.moment.kind.contains('negative'))
        .toList();
    final bottom = result.steel
        .where((s) => s.moment.kind.contains('positive'))
        .toList();
    final spanMiddle = result.steel
        .where((s) => s.moment.kind.contains('span midspan'))
        .toList();

    pw.Widget band(String heading, List<FlatSlabSteel> bars) => pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        ReportShell.heading(f, lang, heading),
        pw.SizedBox(height: 2),
        for (final s in bars)
          ReportShell.row(
            f,
            lang,
            '${s.moment.direction} \u00b7 ${s.moment.strip}',
            '${_f(s.barDiaMm)} @ ${_f(s.spacingMm)}',
            'mm',
            '${_f(s.asProvidedMm2)} mm2/m provided, '
                '${_f(s.asRequiredMm2)} mm2/m required',
            s.ok ? 'PASS' : 'FAIL',
          ),
        pw.SizedBox(height: 8),
      ],
    );

    final length = input.midspanTopLengthMm;
    final flow = <pw.Widget>[
      ReportShell.heading(f, lang, 'THE SECTION'),
      pw.SizedBox(height: 2),
      ReportShell.row(f, lang, 'Thickness', _f(input.thicknessMm), 'mm',
          'the panel it was designed for', 'INPUT'),
      ReportShell.row(f, lang, 'Clear cover', _f(input.coverMm), 'mm',
          'the durability and fire cover the project holds', 'INPUT'),
      ReportShell.row(f, lang, 'Main bar', _f(input.barDiaMm), 'mm',
          'the diameter the steel area works out to', 'INPUT'),
      pw.SizedBox(height: 8),
      band('BOTTOM STEEL', bottom),
      band('TOP STEEL AT THE COLUMN FACES \u00b7 6-5', top),
      band('TOP STEEL AT THE MIDDLE OF THE SPAN \u00b7 6-19', spanMiddle),
      ReportShell.row(
        f,
        lang,
        'Length of the span-middle top bars',
        length == null ? '\u2014' : _f(length),
        length == null ? '' : 'mm',
        length == null
            ? 'the clause gives the moment, not the length'
            : 'entered by the engineer, not computed by the clause',
        length == null ? 'NOT COMPUTED' : 'ENTERED',
      ),
    ];

    return ReportShell.page(
      f: f,
      lang: lang,
      member: '$member \u00b7 detailing',
      subtitle: docTrf(
        lang,
        'bars, cover and thickness \u00b7 {0} mm slab \u00b7 fcu {1}',
        [_f(input.thicknessMm), _f(input.fcu)],
      ),
      projectName: projectName,
      revision: revision,
      date: date ?? DateTime.now(),
      isDemo: isDemo,
      meta: [
        (docTr(lang, 'State'), stateWord),
        (docTr(lang, 'Sheet'), docTr(lang, 'detailing')),
      ],
      flow: flow,
      drawing: (height) => _FlatSlabSection(
        f: f,
        lang: lang,
        input: input,
        result: result,
      ).build(height),
      note: stateNote,
      documentTitle: '$member detailing \u2014 $projectName',
      sheetNumber: sheetNumber + 1,
      sheetCount: sheetCount,
      minDrawingHeight: 150,
    );
  }
}

/// The section, on the page: the concrete, the bars, and the two groups of top
/// steel drawn apart with the sentence that says they are not one bar.
class _FlatSlabSection {
  _FlatSlabSection({
    required this.f,
    required this.lang,
    required this.input,
    required this.result,
  });

  final ReportFonts f;
  final String lang;
  final FlatSlabInput input;
  final FlatSlabResult result;

  pw.Widget build(double height) {
    final span = input.spanXM <= 0 ? 1.0 : input.spanXM;
    final mid = input.midspanTopLengthMm;
    return pw.Container(
          height: height,
          alignment: pw.Alignment.center,
          child: pw.Column(
            mainAxisAlignment: pw.MainAxisAlignment.center,
            children: [
              pw.CustomPaint(
                // The canvas is the room the sheet gave the drawing, and the
                // section is drawn to fill it. A section drawn at a fixed size
                // inside a box it did not measure is what left 120 mm of white
                // above a 30 mm band: the box was the drawing's space, and the
                // drawing was not using it.
                // Everything the box has, less the two lines of caption that
                // sit under it: the box is the drawing's, not a frame it has
                // to fit inside.
                size: PdfPoint(520, height - 40),
                painter: (canvas, size) {
                  final w = size.x;
                  final h = size.y;
                  final ink = PdfColor.fromInt(0xFF222222);
                  // Real geometry sets the proportions along the span; the
                  // vertical sizes are fractions of the box the sheet gave.
                  final t = h * 0.26;
                  final top = h * 0.52;
                  final colW =
                      ((input.columnXmm / 1000 / span) * w).clamp(w * 0.05, w);
                  // The column is a 400 mm square: in section it passes
                  // through the slab, half above and half below, because that
                  // is how a slab sits on a column. Drawn under the slab only
                  // it read as a strip hung from a slab.
                  final colH = t * 1.6;
                  // The slab runs from the centreline of one column to the
                  // other, so nothing the section draws falls outside the box.
                  final xL = colW / 2;
                  final xR = w - colW / 2;
                  canvas
                    ..setStrokeColor(ink)
                    ..setLineWidth(0.9);
                  // the columns first, so the slab's outline crosses them
                  for (final x in [xL, xR]) {
                    canvas
                      ..drawRect(
                        x - colW / 2,
                        top - colH / 2,
                        colW,
                        colH,
                      )
                      ..strokePath();
                  }
                  canvas
                    ..drawRect(xL, top, xR - xL, t)
                    ..strokePath();
                  // bottom steel, inside the concrete
                  canvas
                    ..setStrokeColor(PdfColor.fromInt(0xCC2222))
                    ..setLineWidth(1.2)
                    ..moveTo(xL, top + t * 0.22)
                    ..lineTo(xR, top + t * 0.22)
                    ..strokePath();
                  // the face bars, over both columns, their own group
                  for (final x in [xL, xR]) {
                    final dir = x == xL ? 1.0 : -1.0;
                    canvas
                      ..moveTo(x, top + t * 0.78)
                      ..lineTo(x + dir * (xR - xL) * 0.16, top + t * 0.78)
                      ..strokePath();
                  }
                  // the span-middle bars, apart from them
                  final midX = (xL + xR) / 2;
                  final half = (xR - xL) * 0.05;
                  canvas
                    ..setStrokeColor(PdfColor.fromInt(0xE07B00))
                    ..setLineWidth(1.8)
                    ..moveTo(midX - half, top + t * 0.78)
                    ..lineTo(midX + half, top + t * 0.78)
                    ..strokePath();
                  // A bar without a length is drawn broken: the break is the
                  // app saying it has no number, and it goes away the moment
                  // the engineer enters one.
                  if (mid == null) {
                    canvas
                      ..setLineWidth(2.6)
                      ..setStrokeColor(PdfColor.fromInt(0xFFFFFF))
                      ..moveTo(midX - half * 0.15, top + t * 0.78)
                      ..lineTo(midX + half * 0.15, top + t * 0.78)
                      ..strokePath()
                      ..setStrokeColor(PdfColor.fromInt(0xE07B00));
                  }
                },
              ),
              pw.SizedBox(height: 2),
              // The dimensions the section is drawn to, in words: a drawing
              // that leaves its top quarter blank reads as unfinished, and the
              // span and thickness are what the reader measures off it anyway.
              pw.Text(
                docTrf(
                  lang,
                  'span {0} m \u00b7 thickness {1} mm \u00b7 column {2} x {3} mm',
                  [
                    _f(input.spanXM),
                    _f(input.thicknessMm),
                    _f(input.columnXmm),
                    _f(input.columnYmm),
                  ],
                ),
                style: f.t(7, color: ReportShell.muted),
                textAlign: pw.TextAlign.center,
              ),
              pw.SizedBox(height: 3),
              pw.Text(
                docTr(
                  lang,
                  'the bars at the column face and the bars at the middle of '
                  'the span are two groups - not one continuous bar',
                ),
                style: f.t(7),
                textAlign: pw.TextAlign.center,
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                mid == null
                    ? docTr(
                        lang,
                        'span-middle top bars: length \u2014 (the clause gives '
                        'the moment, not the length)',
                      )
                    : docTrf(
                        lang,
                        'span-middle top bars: {0} mm (entered by the engineer)',
                        [_f(mid)],
                      ),
                style: f.t(7, color: ReportShell.muted),
                textAlign: pw.TextAlign.center,
              ),
            ],
          ),
        );
  }

  String _f(double v) => v == 0 ? '0' : v.toStringAsFixed(0);
}
