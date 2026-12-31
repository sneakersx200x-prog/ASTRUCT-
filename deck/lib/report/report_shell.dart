import '../engine/input/text/language.dart';
import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'identity.dart';
import 'arabic_shape.dart';
import 'bidi_runs.dart';
import 'bar_shape.dart';
import 'citation.dart';
import '../engine/input/tools/bar_schedule.dart';
import 'doc_l10n.dart';
import 'drawing_palette.dart';
import 'report_fonts.dart';

/// What a printed steel value says about a bar: there is one, there is none
/// because the count came back zero, or there is no count at all.
enum BarReading { bar, none, notComputed }

/// The parts every report sheet shares: the page box, the title block, the
/// table rows and the footer.
///
/// The footer lives here because it is the one thing on a sheet that must never
/// be lost: it is his name and his code. It is positioned in the page box, not
/// carried by the flow, and [page] keeps its height clear at the end of the
/// flow so nothing can run under it.
bool _isArabic(String lang) =>
    lang.toLowerCase().startsWith('ar');

class ReportShell {
  /// Every string this shell sets in the Latin style, with the place it came
  /// from: the check on the strip.
  ///
  /// The report writers are English by design and the engines are not - a
  /// column label is 'داخلي | interior' in the engine and 'interior' on the
  /// page - so something has to strip the Arabic half, and until this list
  /// existed nothing tested that it happened. Recorded in debug builds only;
  /// release builds compile it away.
  static final List<String> audit = [];

  static String _cap(String s) {
    assert(() {
      audit.add('${_caller()}\u0001$s');
      return true;
    }());
    return s;
  }

  /// The first frame outside this file: the writer that handed the string in.
  static String _caller() {
    for (final frame in StackTrace.current.toString().split('\n')) {
      if (!frame.contains('report_shell.dart')) {
        final m = RegExp(r'(\S+\.dart):(\d+)').firstMatch(frame);
        if (m != null) return '${m.group(1)}:${m.group(2)}';
      }
    }
    return '?';
  }

  /// The tag legend, written once. It lived in two sheets as the same sentence
  /// and in two more as near-copies; a legend that drifts between sheets is a
  /// sheet that explains its tags differently from the sheet beside it.
  static const String tagLegend =
      'Checks marked CODE-VERIFIED were made against the clause named beside them. '
      'ARITHMETIC ONLY means the arithmetic was checked and the clause behind it was not. '
      'REVIEW means a value could not be established and nothing was assumed to fill it.';

  static const ink = PdfColor.fromInt(0xFF11161C);
  static const muted = PdfColor.fromInt(0xFF5C6672);
  static const rule = PdfColor.fromInt(0xFFB9C0C7);
  static const band = PdfColor.fromInt(0xFFF2F4F6);

  /// The page's bottom margin, in points from the page edge.
  static const bottomMargin = 26.0;

  /// Height the pinned footer occupies, kept clear at the end of the flow.
  static const footerReserve = 56.0;

  /// Where the pinned footer's bottom edge sits, in points from the page bottom.
  static const footerBottomY = bottomMargin;

  static const pageWidth = 595.276;
  static const pageHeight = 841.89;
  static const topMargin = 32.0;
  static const sideMargin = 38.0;

  /// The sheet: flow at the top, the drawing taking what is left, the footer
  /// pinned to the bottom margin whatever the flow does.
  /// The text as it goes on the page: the document's own language, and the
  /// Arabic shaped, because the writer does not join letters and an unshaped
  /// sentence prints as loose letters in the wrong order.
  /// Every string as it goes on the paper, after the language was applied.
  /// [audit] records what a writer handed in; this records what the sheet says,
  /// and the two are the same only in English. The check on a sheet being one
  /// language reads this one. Debug builds only, like [audit].
  static final List<String> paper = [];

  /// The same path the shell's own text takes, for a writer that sets a
  /// paragraph itself: translated, shaped, and recorded in [paper].
  static String say(String lang, String text) => _s(lang, text);

  /// Whether the document is set in Arabic, for a writer that has to choose a
  /// box's direction itself.
  static bool isArabic(String lang) => DocLang.isArabic(lang);

  /// One paragraph broken into the lines the sheet draws, in reading order.
  ///
  /// The writer wraps left to right, so an Arabic paragraph printed its first
  /// line at the bottom of the block and the reader met the last sentence
  /// first. The lines are decided here, before the writer sees the text, and
  /// each one is shaped on its own: a letter takes its form from its
  /// neighbours, and a line break ends the join. Every candidate line is
  /// measured by laying the real text out in the real style, not estimated.
  static List<String> wrapText(
    pw.Context ctx,
    String lang,
    String text,
    pw.TextStyle style, {
    required double maxWidth,
  }) {
    final String clean = withoutIsolates(text);
    final bool arabic = DocLang.isArabic(lang);
    final String logical = arabic ? docTrSentence(lang, clean) : clean;
    double measure(String line) {
      final w = pw.Text(line, style: style);
      w.layout(ctx, const pw.BoxConstraints());
      return w.box!.width;
    }

    final List<String> lines = wrapArabic(
      logical,
      maxWidth: maxWidth,
      widthOf: measure,
      shape: arabic,
    );
    assert(() {
      paper.addAll(lines);
      return true;
    }());
    return lines;
  }

  /// The paragraph as the page draws it: the wrapped lines, one under the
  /// other, in the order they were read.
  static pw.Widget paragraph(
    pw.Context ctx,
    String lang,
    String text,
    pw.TextStyle style, {
    required double maxWidth,
  }) {
    final List<String> lines = wrapText(ctx, lang, text, style, maxWidth: maxWidth);
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: <pw.Widget>[
        for (final String line in lines) pw.Text(line, style: style),
      ],
    );
  }

  /// The same path, for a sentence with values in it: the key carries `{0}`,
  /// `{1}` where the values go, and the values are handed in beside it. A
  /// sentence the sheet builds by pasting a number into English words cannot be
  /// translated as one string, and a translator handed the finished sentence
  /// breaks the moment the engine changes a word.
  static String sayf(String lang, String text, List<String> args) =>
      _s(lang, docTrf(lang, text, args));

  static String _s(String lang, String text) {
    // The bidi isolate marks the screens use to keep a number or a name in its
    // own run are zero width on a screen and have no glyph in either bundled
    // face, so the writer asked for one and drew a box. The paper gets its
    // direction from the layout instead: a Latin run in its own box, an Arabic
    // sentence in an Arabic box.
    final clean = withoutIsolates(text);
    var out = DocLang.isArabic(lang)
        ? shapeArabic(docTrSentence(lang, clean))
        // An English sheet prints the code's item letter in Latin. The
        // references in the engine carry the code's item letter in Arabic, and
        // on an English sheet that letter sat inside a Latin clause and the
        // writer reordered the run around it: the page printed the reference
        // split by a middle dot, the letter on the wrong side of it - a clause
        // an engineer cannot read off and quote.
        : clean.replaceAll('\u0623', 'a');
    assert(() {
      paper.add(out);
      return true;
    }());
    return out;
  }

  /// The style the document's language is set in: the Arabic face when the
  /// sheet is Arabic, the Latin one when it is English. A translated sentence
  /// set in the Latin face is boxes, so the two always move together.
  /// The subtitle line, set run by run.
  ///
  /// The line names the code, the member, the panel and the grades in one
  /// string: `… · t 300 mm, fcu 30, fy 420`. Printed as one string inside the
  /// sheet's right-to-left block, the writer placed the neutral punctuation by
  /// the paragraph's direction: `fcu` and `fy` swapped and the comma before
  /// `fy` disappeared into the run beside it. Each run of one script is set in
  /// its own direction here, and the runs are laid out in the order the line
  /// was written, so the grades keep their order and the commas keep their
  /// place.
  static pw.Widget _subtitleLine(ReportFonts f, String lang, String text) {
    final bool arabic = DocLang.isArabic(lang);
    final pw.TextStyle style = _style(f, lang, 7.6, color: muted);
    final List<BidiRun> runs = bidiRuns(withoutIsolates(text));
    if (runs.length < 2) {
      return pw.Text(_s(lang, text), style: style);
    }
    final List<pw.Widget> parts = <pw.Widget>[
      for (final BidiRun r in runs)
        pw.Text(
          r.text,
          style: style,
          // The direction is the run's own, not the paragraph's: a run of
          // digits has no strong character to place it, so it takes the
          // paragraph's direction and a year came out as `2025-203`.
          textDirection: r.rtl ? pw.TextDirection.rtl : pw.TextDirection.ltr,
        ),
    ];
    // The runs are laid out in the order the line was written. An Arabic line
    // reads from the right, so its first run is its rightmost: the list is
    // handed over reversed and the line ends at the right margin.
    return pw.Wrap(
      alignment: arabic ? pw.WrapAlignment.end : pw.WrapAlignment.start,
      // The space between two runs: the runs carry none, because a run's own
      // direction decides which end its first character sits at.
      spacing: 2.1,
      children: arabic ? parts.reversed.toList() : parts,
    );
  }

  static pw.TextStyle _style(
    ReportFonts f,
    String lang,
    double size, {
    pw.FontWeight? weight,
    PdfColor? color,
  }) => DocLang.isArabic(lang)
      // The Arabic face carries a larger body than the Latin one at the same
      // point size, and an Arabic sentence is longer than the English it
      // translates: at the Latin size a table of forty rows grew past the page
      // and the sheet refused to print. Nine tenths of the size gives the same
      // apparent body and keeps the rows on the sheet.
      ? f.ar(size * 0.80, color: color)
      : f.t(size, weight: weight, color: color);

  /// An Arabic sheet reads right to left, so the row's boxes are laid out from
  /// the right. The numbers inside a box keep their own direction: they are
  /// isolated by docTrSentence when the sentence is built.
  static pw.Widget _dir(String lang, pw.Widget child) => DocLang.isArabic(lang)
      ? pw.Directionality(textDirection: pw.TextDirection.rtl, child: child)
      : child;

  /// One run of text, in the direction its own script reads.
  ///
  /// An Arabic sheet's rows are laid out right to left, and a line of Latin
  /// inside them came out mirrored: the heading printed as its own words
  /// backwards on the first Arabic render, because the whole line was set on an
  /// RTL base. A string with no Arabic letter in it is a Latin string whatever
  /// the sheet's language is, and it is set left to right in its own box.
  static pw.Widget _t(
    String lang,
    String text,
    pw.TextStyle style, {
    pw.TextAlign? align,
  }) {
    final arabic = DocLang.isArabic(lang);
    final latinRun = arabic && !RegExp(r'[\u0600-\u06FF]').hasMatch(text);
    // Shaped text is already in the order it prints: [shapeArabic] reversed it
    // and joined its letters, so an RTL base reverses it a second time and the
    // line came out as its own words backwards. Only text that has not been
    // shaped yet takes the sheet's direction.
    final shaped = RegExp(r'[\uFE70-\uFEFF]').hasMatch(text);
    // The direction is set on the text itself and not by wrapping it: a
    // Directionality widget inside a fixed-width box hands the Text an unbounded
    // width, so it stopped wrapping and printed over the box beside it.
    return pw.Text(
      text,
      style: style,
      textAlign: align,
      textDirection: (latinRun || shaped) ? pw.TextDirection.ltr : null,
    );
  }

  /// A sheet, in either language: one fixed page, the tables at the top and
  /// the drawing filling whatever is left.
  ///
  /// Arabic was a flowing page for a while, because an Arabic row is taller and
  /// an Arabic sentence longer. It cost the one thing a sheet cannot lose: the
  /// Arabic set ran 87 pages for 50 sheets, so "look at sheet 10" was page 10
  /// in one language and page 11 in the other. Sheet N is page N in both, and
  /// the Arabic body is set tight enough to fit the same page the English one
  /// does. A sheet that does not fit throws, rather than flowing.
  static pw.Page page({
    required ReportFonts f,
    required String lang,
    required String member,
    required String subtitle,
    required String projectName,
    required String revision,
    required DateTime date,
    required bool isDemo,
    required List<(String, String)> meta,
    required List<pw.Widget> flow,
    required pw.Widget Function(double height) drawing,
    required String note,
    required String documentTitle,
    bool showDrawing = true,
    int sheetNumber = 1,
    int sheetCount = 1,
    double? minDrawingHeight,
    PdfPageFormat? paper,
  }) => _fixedPage(
    paper: paper,
    f: f,
    lang: lang,
    member: member,
    subtitle: subtitle,
    projectName: projectName,
    revision: revision,
    date: date,
    isDemo: isDemo,
    meta: meta,
    flow: flow,
    drawing: drawing,
    note: note,
    documentTitle: documentTitle,
    showDrawing: showDrawing,
    sheetNumber: sheetNumber,
    sheetCount: sheetCount,
    // The writer's floor travels with the page: without this line the shell
    // took its own default and every writer's number was ignored.
    minDrawingHeight: minDrawingHeight,
  );

  static pw.Page _fixedPage({
    required ReportFonts f,
    required String lang,
    required String member,
    required String subtitle,
    required String projectName,
    required String revision,
    required DateTime date,
    required bool isDemo,
    required List<(String, String)> meta,
    required List<pw.Widget> flow,
    required pw.Widget Function(double height) drawing,
    required String note,
    required String documentTitle,

    /// A sheet that is all table, like the bar schedule, has nothing to draw.
    /// It says so here rather than printing an empty DRAWING heading with a
    /// blank box under it, which reads as a drawing that failed to appear.
    bool showDrawing = true,
    int sheetNumber = 1,
    int sheetCount = 1,

    /// The least the drawing may be given: the height at which this drawing
    /// still prints at the smallest scale its sheet claims.
    ///
    /// There is no default. It was a round 90 for every sheet, and 90 is below
    /// what a 450 mm column section needs at 1:25 - so the guard passed a
    /// drawing into a space it could not print in. A floor that is lower than
    /// the drawing's need is not a guard, it is a false statement, so a sheet
    /// that draws must hand its own number in and the shell refuses to build
    /// one that does not.
    double? minDrawingHeight,

    /// The paper this sheet prints on. A4 unless the sheet says otherwise: a
    /// sheet that lays itself out for one width and prints on another is a
    /// drawing measured against paper that is not there.
    PdfPageFormat? paper,
  }) {
    // The paper is a property of the sheet's kind, not of whether its content
    // happened to fit: a sheet with a drawing is A3, a sheet that is a table
    // only is A4. Deciding by what fits makes the same sheet come out A4 on one
    // project and A3 on another, and the man holding it cannot tell why.
    final PdfPageFormat format =
        paper ?? (showDrawing ? PdfPageFormat.a3 : PdfPageFormat.a4);
    final double sheetW = format.width;
    final double sheetH = format.height;
    // One sheet is one page, in both languages, always.
    //
    // A flowing page here let a sheet run onto a second page whenever its
    // rows did not fit, which fixes one defect and opens a worse one: the
    // Arabic set came out 51 pages against the English 52, so «look at sheet
    // 10» meant page 10 in one language and page 11 in the other. The set's
    // numbering is what a site instruction is written in.
    //
    // A table that does not fit one page is therefore paginated by the sheet
    // itself, by a fixed number of rows per page (see SchedulePdfReport.pages):
    // the same data takes the same number of pages in either language, every
    // page is an ordinary page carrying its own column header, and no row is
    // painted outside the page box - which is what `pw.Page` silently does to
    // whatever runs past the foot.
    return pw.Page(
      pageFormat: format,
      margin: const pw.EdgeInsets.fromLTRB(
        sideMargin,
        topMargin,
        sideMargin,
        bottomMargin,
      ),
      build: (ctx) {
        // How much room the flow has, measured before it is laid out: the
        // title block, the meta strip, the caption and the footer's reserve
        // are fixed costs, and a drawing sheet also needs its heading and the
        // ninety points the guard below will not go under. Each of these is a
        // fresh widget, so measuring it does not touch the one on the page.
        double heightOf(pw.Widget w) {
          w.layout(
            ctx,
            pw.BoxConstraints(maxWidth: sheetW - sideMargin * 2),
          );
          return w.box!.height;
        }

        final _floor = _drawingFloor(
          showDrawing,
          minDrawingHeight,
          documentTitle,
        );
        final fixed =
            heightOf(
              titleBlock(
                f,
                lang: lang,
                member: member,
                subtitle: subtitle,
                projectName: projectName,
                revision: revision,
                date: date,
                isDemo: isDemo,
                sheetNumber: sheetNumber,
                sheetCount: sheetCount,
              ),
            ) +
            5 +
            heightOf(metaStrip(f, lang, meta)) +
            6 +
            4 +
            heightOf(
              paragraph(
                ctx,
                lang,
                _cap(note),
                _style(f, lang, 6.4, color: muted),
                maxWidth: sheetW - sideMargin * 2,
              ),
            ) +
            footerReserve +
            (showDrawing
                ? heightOf(heading(f, lang, 'DRAWING')) +
                      2 +
                      _drawingFloor(
                        showDrawing,
                        minDrawingHeight,
                        documentTitle,
                      )
                : 0);
        final flowLimit = sheetH - topMargin - bottomMargin - fixed;

        return pw.Stack(
          children: [
            pw.Positioned.fill(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  titleBlock(
                    f,
                    lang: lang,
                    member: member,
                    subtitle: subtitle,
                    projectName: projectName,
                    revision: revision,
                    date: date,
                    isDemo: isDemo,
                    sheetNumber: sheetNumber,
                    sheetCount: sheetCount,
                  ),
                  pw.SizedBox(height: 5),
                  metaStrip(f, lang, meta),
                  pw.SizedBox(height: 6),
                  // The flow is one item, so it is laid out whole and its own
                  // height is known before the page is painted. A table that
                  // does not fit used to be cut here in silence: the column
                  // broke, the rest of the rows were never laid out, and the
                  // sheet printed as if it were complete. It throws instead.
                  _CheckedFlow(
                    children: [
                      for (var i = 0; i < flow.length; i++)
                        measure == null
                            ? flow[i]
                            : _Measured(
                                'flow',
                                i,
                                documentTitle,
                                sheetNumber,
                                flow[i],
                              ),
                    ],
                    limit: flowLimit,
                    sheet: documentTitle,
                    sheetNumber: sheetNumber,
                  ),
                  pw.SizedBox(height: 4),
                  if (showDrawing) ...[
                    heading(f, lang, 'DRAWING'),
                    pw.SizedBox(height: 2),
                    pw.Expanded(
                      child: pw.LayoutBuilder(
                        builder: (ctx, box) {
                          final left = (box?.maxHeight ?? 0) - 22;
                          measure?.call(
                            'drawing',
                            0,
                            documentTitle,
                            sheetNumber,
                            PdfRect.fromPoints(
                              const PdfPoint(0, 0),
                              PdfPoint(left, left),
                            ),
                          );
                          // If the tables ever grow until nothing is left for the
                          // drawing, the sheet fails loudly instead of pushing words
                          // off the page the way the footer once was pushed.
                          if (left < _floor) {
                            throw StateError(
                              'page content does not fit: '
                              '${left.toStringAsFixed(0)} pt left for the '
                              'drawing on the $documentTitle sheet, and the '
                              'drawing needs ${_floor.toStringAsFixed(1)} '
                              'pt at the smallest scale it may print at',
                            );
                          }
                          return drawing(left);
                        },
                      ),
                    ),
                  ] else
                    // A sheet that declares it has no drawing does not hold the
                    // drawing's room open. The Spacer here was an Expanded: it
                    // ate exactly the space the drawing would have used and
                    // pinned the caption to the foot, four hundred points below
                    // the table it describes. That is right on a sheet that
                    // draws - a note sits above the title block - and wrong on
                    // one that has said it does not draw.
                    pw.SizedBox(height: 8),
                  // The caption is the last thing on the sheet and the smallest:
                  // every point it takes comes straight out of the drawing above
                  // it, so it is set at the smallest size that still reads.
                  (measure == null
                      ? paragraph(
                          ctx,
                          lang,
                          _cap(note),
                          _style(f, lang, 6.4, color: muted),
                          maxWidth: sheetW - sideMargin * 2,
                        )
                      : _Measured(
                          'note',
                          0,
                          documentTitle,
                          sheetNumber,
                          paragraph(
                            ctx,
                            lang,
                            _cap(note),
                            _style(f, lang, 6.4, color: muted),
                            maxWidth: sheetW - sideMargin * 2,
                          ),
                        )),
                  pw.SizedBox(height: footerReserve),
                ],
              ),
            ),
            pw.Positioned(left: 0, right: 0, bottom: 0, child: footer(f, lang)),
          ],
        );
      },
    );
  }

  /// The height a drawing needs, and a refusal to guess it.
  ///
  /// A sheet that draws and does not say how much room its drawing needs is a
  /// sheet whose guard would be somebody else's number - which is exactly how
  /// the column sheet came to be refused at 87 pt by a floor of 90 that was
  /// below its own need.
  static double _drawingFloor(
    bool showDrawing,
    double? minDrawingHeight,
    String documentTitle,
  ) {
    if (!showDrawing) return 0;
    if (minDrawingHeight == null) {
      throw StateError(
        'the $documentTitle sheet draws and does not say how much room its '
        'drawing needs: pass minDrawingHeight',
      );
    }
    return minDrawingHeight;
  }

  static pw.Widget titleBlock(
    ReportFonts f, {
    required String lang,
    required String member,
    required String subtitle,
    required String projectName,
    required String revision,
    required DateTime date,
    required bool isDemo,
    int sheetNumber = 1,
    int sheetCount = 1,
  }) => pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(kAppName, style: f.t(17, weight: pw.FontWeight.bold)),
              pw.Text(
                _s(lang, 'Integrated RC Design & Quantity Takeoff'),
                style: _style(f, lang, 7.4, color: muted),
              ),
            ],
          ),
          pw.Spacer(),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(
                _s(lang, _cap(member)),
                style: _style(f, lang, 11.5, weight: pw.FontWeight.bold),
              ),
              _subtitleLine(f, lang, _cap(subtitle)),
            ],
          ),
        ],
      ),
      pw.SizedBox(height: 5),
      pw.Text(_s(lang, 'Project'), style: _style(f, lang, 6.6, color: muted)),
      pw.SizedBox(height: 1),
      // A project name in Arabic is shaped and set in the Arabic face: the
      // writer does not join letters, so an unshaped name prints as loose
      // letters in the wrong order.
      pw.Text(
        shapeArabic(projectName),
        style: projectName.runes.any((c) => c >= 0x0600 && c <= 0x06FF)
            ? f.ar(10)
            : f.t(10, weight: pw.FontWeight.bold),
      ),
      if (isDemo)
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 1),
          child: pw.Text(
            _s(lang, 'demo model, not a project of his'),
            style: _style(f, lang, 7.2, color: muted),
          ),
        ),
      pw.SizedBox(height: 5),
      pw.Container(height: 0.8, color: ink),
      pw.SizedBox(height: 3),
      pw.Row(
        children: [
          // The label is translated and the value is appended as it is: a
          // revision is a letter, and a dictionary keyed on 'Revision {}' never
          // matched it, so the Arabic sheet printed 'Revision A'.
          pw.Text(
            '${_s(lang, 'Date')}  '
            '${date.year}-${date.month.toString().padLeft(2, '0')}'
            '-${date.day.toString().padLeft(2, '0')}',
            style: _style(f, lang, 7.8),
          ),
          pw.SizedBox(width: 16),
          pw.Text(
            '${_s(lang, 'Revision')}  $revision',
            style: _style(f, lang, 7.8),
          ),
          pw.Spacer(),
          // "Sheet 1 of 2" written as one string printed "2 من 1 ورقة" on an
          // Arabic sheet: the pdf writer lays a Latin digit run inside a
          // right-to-left paragraph in the paragraph's direction, so the two
          // numbers swapped places. One box per run, in a left-to-right row
          // that is filled from the right on an Arabic sheet, keeps each run
          // in its own order - the same shape `_subtitle` uses on the cover.
          sheetLine(f, lang, sheetNumber, sheetCount),
        ],
      ),
    ],
  );

  /// The sheet's own line: "Sheet 1 of 2", one run per box.
  static pw.Widget sheetLine(
    ReportFonts f,
    String lang,
    int number,
    int total,
  ) {
    final pw.TextStyle style = _style(f, lang, 7.8, color: muted);
    final List<pw.Widget> runs = <pw.Widget>[
      pw.Text(_s(lang, 'Sheet'), style: style),
      pw.SizedBox(width: 3),
      pw.Text('$number', style: style),
      pw.SizedBox(width: 3),
      pw.Text(_s(lang, 'of'), style: style),
      pw.SizedBox(width: 3),
      pw.Text('$total', style: style),
    ];
    return pw.Directionality(
      textDirection: DocLang.isArabic(lang)
          ? pw.TextDirection.rtl
          : pw.TextDirection.ltr,
      child: pw.Row(mainAxisSize: pw.MainAxisSize.min, children: runs),
    );
  }

  static pw.Widget metaStrip(
    ReportFonts f,
    String lang,
    List<(String, String)> entries,
  ) => pw.Container(
    width: double.infinity,
    color: band,
    padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 7),
    // Left to right even on an Arabic sheet, with the entries in reverse order
    // so the strip still reads from the right. The pdf library embeds every run
    // of text inside a right-to-left paragraph with U+202A/U+202B/U+200E/
    // U+202C, and neither bundled face has a glyph for those, so each value
    // carried a stray mark on the paper. Laid out left to right there is no
    // right-to-left paragraph to embed.
    child: pw.Directionality(
      textDirection: pw.TextDirection.ltr,
      child: pw.Wrap(
        spacing: 16,
        children: [
          for (final e in entries)
            // The label and the value are translated apart: a meta entry is a
            // pair the writer built ('Factored areal', '12.853 kN/m²'), and the
            // dictionary carries the two, not the pair joined.
            //
            // And they are two boxes, not one string. A line that mixes an
            // Arabic label with a Latin value is embedded by the pdf library
            // with U+202A/U+202B/U+200E/U+202C around the Latin run, and neither
            // bundled face has a glyph for those, so the page carried a small
            // stray mark before every value - visible at 220 dpi on every sheet.
            // Two boxes cannot be mixed, so nothing is embedded. If someone sees
            // a stray mark on a sheet again, the marks to look for are those
            // four, not the isolates in lib/l10n.dart.
            pw.Row(
              mainAxisSize: pw.MainAxisSize.min,
              children: [
                _t(lang, '${_s(lang, _cap(e.$1))}:', _style(f, lang, 7.6)),
                pw.SizedBox(width: 4),
                // Left to right, always, and the Arabic value is not the
                // exception: `_s` hands back the shaped run in the order the
                // writer draws it, so a right-to-left box here reverses it a
                // second time. The column sheet's Position printed `يلخاد` for
                // `داخلي` on every Arabic sheet - the word backwards, which
                // reads as a name rather than a word.
                pw.Directionality(
                  textDirection: pw.TextDirection.ltr,
                  child: pw.Text(_s(lang, e.$2), style: _style(f, lang, 7.6)),
                ),
              ],
            ),
        ],
      ),
    ),
  );

  static pw.Widget heading(ReportFonts f, String lang, String text) => _dir(
    lang,
    pw.Row(
      children: [
        _t(
          lang,
          _s(lang, _cap(text)),
          _style(f, lang, 8, weight: pw.FontWeight.bold, color: muted),
        ),
        pw.SizedBox(width: 6),
        pw.Expanded(child: pw.Container(height: 0.6, color: rule)),
      ],
    ),
  );

  /// A heading and its rows, as the items of a flow and not as one block.
  ///
  /// A Column is unbreakable, so a flowing page that met one moved the whole
  /// section to the next page: every Arabic sheet took two pages and printed its
  /// number twice. Handed over one item at a time the rows break where the paper
  /// ends, which is what a flowing page is for. Writers spread the result.
  static pw.Widget section(
    ReportFonts f,
    String lang,
    String headingText,
    List<pw.Widget> rows,
  ) => pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [heading(f, lang, headingText), pw.SizedBox(height: 2), ...rows],
  );

  /// One cell, set in the sheet's language and its own direction. For a row
  /// whose cells are not all the same shape, like the schedule's total line.
  /// One cell of a table.
  ///
  /// [runs] sets a value that mixes scripts - `16.24 kN/m2 · Eq (3-1) p.3-2` -
  /// one run of a script at a time, each in its own direction. Handed over as
  /// one string inside a right-to-left block, the punctuation between the runs
  /// is placed by the paragraph: a citation came out mirrored (`p.6-16` as
  /// `16-6-2-4`) and a table number lost its brackets. A label is a sentence
  /// and needs none of it, so the plain path stays the default.
  static pw.Widget cell(
    ReportFonts f,
    String lang,
    String text,
    double width, {
    bool bold = false,
    bool runs = false,
  }) => pw.SizedBox(
    width: width,
    child: runs
        ? _runsLine(
            f,
            lang,
            text,
            7.4,
            bold: bold,
            align: DocLang.isArabic(lang) ? pw.TextAlign.right : null,
          )
        : _t(
            lang,
            _s(lang, text),
            _style(f, lang, 7.4, weight: bold ? pw.FontWeight.bold : null),
            align: DocLang.isArabic(lang) ? pw.TextAlign.right : null,
          ),
  );

  /// A line of mixed scripts, one run at a time, in the order it was written.
  static pw.Widget _runsLine(
    ReportFonts f,
    String lang,
    String text,
    double size, {
    bool bold = false,
    pw.TextAlign? align,
  }) {
    final bool arabic = DocLang.isArabic(lang);
    final pw.TextStyle style = _style(
      f,
      lang,
      size,
      weight: bold ? pw.FontWeight.bold : null,
    );
    final List<BidiRun> runs = bidiRuns(withoutIsolates(text));
    if (runs.length < 2) return _t(lang, _s(lang, text), style, align: align);
    final List<pw.Widget> parts = <pw.Widget>[
      for (final BidiRun r in runs)
        pw.Text(
          r.text,
          style: style,
          textDirection: r.rtl ? pw.TextDirection.rtl : pw.TextDirection.ltr,
        ),
    ];
    return pw.Wrap(
      alignment: arabic ? pw.WrapAlignment.end : pw.WrapAlignment.start,
      spacing: 2.1,
      children: arabic ? parts.reversed.toList() : parts,
    );
  }

  /// A row of a table that is not the standard label, value, unit, source
  /// shape: a list of cells, each with its own width, set in the sheet's
  /// language and laid out in the sheet's direction.
  ///
  /// The bar schedule's row was the last one built by hand inside a writer, and
  /// it stayed English and left to right on an Arabic sheet for exactly that
  /// reason. A writer with a table of its own gets this, not a private copy.
  static pw.Widget cells(
    ReportFonts f,
    String lang,
    List<(String, double)> cells, {
    bool bold = false,
    double vertical = 1.4,
  }) {
    final arabic = DocLang.isArabic(lang);
    final boxes = [
      for (final (text, width) in cells)
        pw.SizedBox(
          width: width,
          child: _t(
            lang,
            _s(lang, text),
            _style(f, lang, 7.4, weight: bold ? pw.FontWeight.bold : null),
            align: arabic ? pw.TextAlign.right : null,
          ),
        ),
    ];
    final built = pw.Padding(
      padding: pw.EdgeInsets.symmetric(vertical: vertical),
      child: pw.Row(children: arabic ? boxes.reversed.toList() : boxes),
    );
    return measure == null ? built : _Measured('row', 0, '', 0, built);
  }

  /// A steel row: the bar's shape drawn beside its call, and the weight per
  /// metre beside the diameter.
  ///
  /// A table that prints `Ø16 @ 170` leaves the bar-bender to work the shape
  /// out, and the weight is the number a quantity is checked against. Both come
  /// from the bar itself: the shape from [paintBarShape] and the weight from the
  /// engine's d^2/162.2, never from a table typed here.
  static pw.Widget steelRow(
    ReportFonts f,
    String lang,
    String label,
    String value,
    String unit,
    String source,
    String tag, {
    required ScheduleShape shape,
    required double diaMm,
    double cutMm = 0,
    SourceKind sourceKind = SourceKind.engine,
    int? barCount,
  }) {
    // A row whose value is zero has no bar in it: a shape beside it says "this
    // steel is there", which is a lie on a sheet a bender works from. The same
    // rule for a minimum, which describes a floor and not a bar.
    //
    // A row that carries a call like `34 Ø16` has no single number in its value
    // cell, so the caller hands the count in: without it the cell would read as
    // "not computed" and the bars would go undrawn.
    final bool has = barCount != null
        ? barCount > 0
        : readBar(value) == BarReading.bar;
    if (!has) {
      return row(f, lang, label, value, unit, source, tag, sourceKind: sourceKind);
    }
    // Page elements, not a picture: the shape prints at A1 as sharply as at A4,
    // and a man scaling off the sheet can tell the bar from the rule beside it.
    final pw.Widget shapeBox = pw.SizedBox(
      width: 34,
      height: 12,
      child: barShapeWidget(shape: shape, diaMm: diaMm, cutMm: cutMm),
    );
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: <pw.Widget>[
        pw.Row(
          children: <pw.Widget>[
            shapeBox,
            pw.SizedBox(width: 6),
            pw.Expanded(
              child: row(
                f,
                lang,
                label,
                value,
                unit,
                // The sentence is translated before the bar's own numbers are
                // appended: the dictionary holds "sagging, from M", not that
                // sentence with a diameter and a weight stuck on its end.
                docTr(lang, source),
                tag,
                sourceKind: sourceKind,
                // The diameter once. A row whose source already prints the call
                // (`Ø12 @ 280 mm`) put the diameter on the end of the row a
                // second time, and a reader skimming a table of diameters takes
                // the second one for another bar: the weight stands alone there.
                latinAfter: RegExp(r'Ø\d').hasMatch(source)
                    ? '${barKgPerMeter(diaMm).toStringAsFixed(3)} kg/m'
                    : 'Ø${diaMm.round()} · '
                        '${barKgPerMeter(diaMm).toStringAsFixed(3)} kg/m',
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Whether a printed value is a bar's quantity: a number above zero, in
  /// either digit set.
  ///
  /// Three states, not two: a bar, no bar, and a value that is not a number at
  /// all - `—`, or an empty cell. The third is not a zero and not a bar: the
  /// sheet prints it because the number was never computed, and a shape beside
  /// it would claim steel that nobody counted.
  static bool hasBar(String value) => readBar(value) == BarReading.bar;

  /// What a printed value says about a bar, in three states rather than two.
  ///
  /// [notComputed] is the cell that never got a number - `—`, or an empty
  /// string - and it is not the same fact as [none]. A zero is a count that came
  /// back zero: the steel is not there. A dash is a count nobody made. Both print
  /// without a shape, and a sheet that mixed them up would let an unrun
  /// calculation read as a passed one.
  static BarReading readBar(String value) {
    final String latin = value.replaceAllMapped(
      RegExp('[\u0660-\u0669]'),
      (m) => '${m.group(0)!.codeUnitAt(0) - 0x0660}',
    );
    final double? n = double.tryParse(latin.trim());
    if (n == null) return BarReading.notComputed;
    return n > 0 ? BarReading.bar : BarReading.none;
  }

  static bool _hasBar(String value) => readBar(value) == BarReading.bar;

  static pw.Widget row(
    ReportFonts f,
    String lang,
    String label,
    String value,
    String unit,
    String source,
    String tag, {
    /// Where the number came from. A row that says nothing is a number the
    /// reader has to take on trust, so the default is the honest one: not
    /// established, printed as a dash.
    SourceKind sourceKind = SourceKind.engine,
    /// A Latin run that follows the citation, set in its own direction. A
    /// string that mixes Arabic and Latin is not one line: the writer reorders
    /// the Latin run inside it, and the bar's Ø printed at the end of the row
    /// ("16 · 1.578 kg/mØ").
    String latinAfter = '',
  }) {
    final arabic = DocLang.isArabic(lang);
    final String sourceCell = Citation(
      kind: sourceKind,
      clause: '',
      detail: source,
    ).forLang(lang);
    final boxes = <pw.Widget>[
      pw.Expanded(
        // The label takes the room the row has left. A fixed width was right on
        // A4 and left a band of white on A3, where the same row has another
        // 250 points to fill.
        flex: arabic ? 5 : 4,
        child: _t(
          lang,
          _s(lang, _cap(label)),
          _style(f, lang, 8),
          align: arabic ? pw.TextAlign.right : null,
        ),
      ),
      pw.SizedBox(
        width: 62,
        child: _t(
          lang,
          _s(lang, _cap(value)),
          _style(f, lang, 8, weight: pw.FontWeight.bold),
          align: pw.TextAlign.right,
        ),
      ),
      pw.SizedBox(width: 5),
      pw.SizedBox(
        width: 32,
        child: _t(
          lang,
          // The printed sheet keeps its units Latin, in every column: mm, m,
          // MPa, kN. A sheet is read and passed to another engineer, and the
          // Latin unit is the one that reads anywhere. The app's own screens
          // are the other way round - they speak Arabic - and that is where
          // the Arabic unit belongs.
          unit,
          _style(f, lang, 7.2, color: muted),
          align: arabic ? pw.TextAlign.right : null,
        ),
      ),
      pw.Expanded(
        flex: 5,
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: <pw.Widget>[
            pw.Flexible(
              child: _t(
                lang,
                _s(lang, _cap(sourceCell)),
                _style(f, lang, 7.2, color: muted),
                align: arabic ? pw.TextAlign.right : null,
              ),
            ),
            if (latinAfter.isNotEmpty) ...<pw.Widget>[
              pw.SizedBox(width: 4),
              // Its own box and its own direction: the bar's call is Latin, and
              // a Latin run inside an Arabic line is reordered to the end.
              pw.Text(
                latinAfter,
                style: f.t(7.2, color: muted),
                textDirection: pw.TextDirection.ltr,
              ),
            ],
          ],
        ),
      ),
      if (tag.isNotEmpty)
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 0.6),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: rule, width: 0.5),
            borderRadius: pw.BorderRadius.circular(1.5),
          ),
          child: _t(
            lang,
            _s(lang, tag),
            _style(f, lang, 6.2, weight: pw.FontWeight.bold, color: muted),
          ),
        ),
    ];
    final built = pw.Padding(
      // An Arabic row is set in a tighter face, so its own air is smaller: at
      // the Latin padding a sheet of fifty rows outgrew the page.
      padding: pw.EdgeInsets.symmetric(vertical: arabic ? 0 : 1.6),
      // The boxes are laid out in the order they are written, and an Arabic
      // sheet reads from the right: the list is reversed here rather than left
      // to a Directionality, because a Directionality reverses the line's runs
      // and not the boxes, and the two rows on the first Arabic render printed
      // their value on top of their label.
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: arabic ? boxes.reversed.toList() : boxes,
      ),
    );
    return measure == null ? built : _Measured('row', 0, '', 0, built);
  }

  /// His name and code. Pinned, so it prints on every sheet of every kind.
  /// A measurement hook. When set, every flow item, the drawing's height and
  /// the caption report their box as the page is laid out. It paints nothing
  /// and takes no space: the hook exists so a sweep can write down where the
  /// last row of a sheet sits, instead of guessing it from the text layer.
  static void Function(
    String kind,
    int index,
    String title,
    int sheetNumber,
    PdfRect box,
  )?
  measure;

  static pw.Widget footer(ReportFonts f, String lang) => pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Container(height: 0.5, color: rule),
      pw.SizedBox(height: 4),
      // One credit line, in the sheet's own language. Both lines used to print
      // on every page: an English sheet carried an Arabic footer under it, and
      // his code appeared twice on one sheet - once reversed by the shaper and
      // once as the Latin line's ID.
      if (_isArabic(lang))
        pw.Text(
          '${shapeArabic(Ownership.copyrightArText)} ${Ownership.copyrightArCode}',
          style: f.ar(7.2),
        )
      else
        pw.Text(Ownership.developedByEnLatin, style: f.t(6.8, color: muted)),
      pw.Text(Ownership.productLine, style: f.t(6.8, color: muted)),
      // The palette, on every page of every report: a PDF drawing has no layer
      // table to say what a colour means, so the sheet says it.
      pw.Text(
        _s(lang, DrawingPalette.legend),
        style: _style(f, lang, 5.8, color: muted),
      ),
    ],
  );
}

/// A widget that reports the box its child was given and then hands the paint
/// straight to it. Zero size of its own, so the page it measures is the page
/// the app prints.
class _Measured extends pw.Widget {
  _Measured(this.kind, this.index, this.title, this.sheet, this.child);

  final String kind;
  final int index;
  final String title;
  final int sheet;
  final pw.Widget child;

  @override
  void layout(
    pw.Context context,
    pw.BoxConstraints constraints, {
    bool parentUsesSize = false,
  }) {
    child.layout(context, constraints, parentUsesSize: parentUsesSize);
    box = child.box;
  }

  @override
  void paint(pw.Context context) {
    super.paint(context);
    // The parent places a child by replacing its box after layout, so the
    // position is only final here, on the way to the paper.
    final placed = box;
    if (placed != null) {
      ReportShell.measure?.call(kind, index, title, sheet, placed);
      // The parent placed this wrapper, not the widget inside it: a flex
      // translates the canvas to its own origin and paints its children in its
      // own coordinates, so the child has to be told where the wrapper was
      // put before it draws.
      child.box = placed;
    }
    child.paint(context);
  }
}

/// The flow of a sheet, laid out whole so its height can be checked against the
/// room it has.
///
/// A plain column in the page breaks when a child runs past the foot: the
/// children after it are never laid out and the page prints as if it were
/// complete. On the Sections sheet that meant a project with twenty-eight beam
/// lines printed its columns table and no beam table at all, with nothing said.
/// This one lays every row out first and refuses the page when they do not fit,
/// the way a drawing sheet already refuses when its drawing has no room.
class _CheckedFlow extends pw.Column {
  _CheckedFlow({
    required super.children,
    required this.limit,
    required this.sheet,
    required this.sheetNumber,
  });

  /// The height the flow may take, in points: the page's content box less the
  /// title block, the meta strip, the caption, the footer's reserve and - on a
  /// sheet with a drawing - the drawing's own floor.
  final double limit;

  final String sheet;
  final int sheetNumber;

  @override
  void layout(
    pw.Context context,
    pw.BoxConstraints constraints, {
    bool parentUsesSize = false,
  }) {
    super.layout(context, constraints, parentUsesSize: parentUsesSize);
    final used = box?.height ?? 0;
    if (used > limit + 0.01) {
      throw StateError(
        'page content does not fit: the flow on sheet $sheetNumber '
        '($sheet) needs ${used.toStringAsFixed(1)} pt and has '
        '${limit.toStringAsFixed(1)} pt - '
        '${(used - limit).toStringAsFixed(1)} pt over',
      );
    }
  }
}
