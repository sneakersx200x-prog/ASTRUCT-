import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'identity.dart';
import 'arabic_shape.dart';
import 'doc_l10n.dart';
import 'drawing_scales.dart';
import 'report_fonts.dart';

/// The parts every report sheet shares: the page box, the title block, the
/// table rows and the footer.
///
/// The footer lives here because it is the one thing on a sheet that must never
/// be lost: it is his name and his code. It is positioned in the page box, not
/// carried by the flow, and [page] keeps its height clear at the end of the
/// flow so nothing can run under it.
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
  static const bottomMargin = kBottomMarginPt;

  /// Height the pinned footer occupies, kept clear at the end of the flow.
  static const footerReserve = kFooterReservePt;

  /// Where the pinned footer's bottom edge sits, in points from the page bottom.
  static const footerBottomY = bottomMargin;

  static const pageWidth = kPageWidthPt;
  static const pageHeight = kPageHeightPt;
  static const topMargin = kTopMarginPt;
  static const sideMargin = kSideMarginPt;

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
    final String clean = text.replaceAll(RegExp(r'[\u2066-\u2069]'), '');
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
    final clean = text.replaceAll(RegExp(r'[\u2066-\u2069]'), '');
    var out = DocLang.isArabic(lang)
        ? shapeArabic(docTrSentence(lang, clean))
        : clean;
    assert(() {
      paper.add(out);
      return true;
    }());
    return out;
  }

  /// The style the document's language is set in: the Arabic face when the
  /// sheet is Arabic, the Latin one when it is English. A translated sentence
  /// set in the Latin face is boxes, so the two always move together.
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
    // The direction is set on the text itself and not by wrapping it: a
    // Directionality widget inside a fixed-width box hands the Text an unbounded
    // width, so it stopped wrapping and printed over the box beside it.
    return pw.Text(
      text,
      style: style,
      textAlign: align,
      textDirection: latinRun ? pw.TextDirection.ltr : null,
    );
  }

  /// One run of the sheet's language, set in the sheet's face: a writer's
  /// sentence that is not a table cell and not a paragraph. The verdict line is
  /// one - the most important sentence on a sheet, so it is set in the ink and
  /// not in the muted grey a note is set in.
  static pw.Widget run(
    ReportFonts f,
    String lang,
    String text, {
    double size = 8,
    bool bold = false,
    PdfColor? color,
  }) => _t(
    lang,
    _s(lang, text),
    _style(f, lang, size, weight: bold ? pw.FontWeight.bold : null, color: color),
  );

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

    /// The paper this sheet is printed on. A4 unless the sheet asks for
    /// another size: the page box is a parameter, not a fact about the
    /// drawing, and a drawing that has to prove it survives a bigger sheet
    /// cannot do it through a constant. A sheet of views passes
    /// [viewSheetPaper]; a sheet of tables keeps the default.
    PdfPageFormat? paper,
  }) => _fixedPage(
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
    paper: paper,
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

    /// The paper. Everything the shell places - the title block, the meta
    /// strip, the flow's limit, the footer - is measured against this box, so
    /// a sheet on another size is the same sheet on another size.
    PdfPageFormat? paper,
  }) {
    final paperW = paper?.width ?? pageWidth;
    final paperH = paper?.height ?? pageHeight;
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
      pageFormat: paper ?? PdfPageFormat.a4,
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
            pw.BoxConstraints(maxWidth: paperW - sideMargin * 2),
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
            4 +
            heightOf(metaStrip(f, lang, meta)) +
            4 +
            // The caption is not a fixed cost any more: it sits in the footer's
            // reserve at the foot of the sheet, beside the line that already
            // lives there, instead of taking a band out of the drawing's room.
            // Twenty-one points is the whole difference between the Arabic slab
            // sheet printing its drawing at 150 pt and refusing to print it at
            // all, and the caption was 13.5 of them.
            footerReserve +
            (showDrawing
                ? heightOf(heading(f, lang, 'DRAWING')) +
                      1 +
                      _drawingFloor(
                        showDrawing,
                        minDrawingHeight,
                        documentTitle,
                      )
                : 0);
        final flowLimit = paperH - topMargin - bottomMargin - fixed;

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
                  pw.SizedBox(height: 3),
                  metaStrip(f, lang, meta),
                  pw.SizedBox(height: 3),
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
                    pw.SizedBox(height: 1),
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
                    pw.Spacer(),
                  pw.SizedBox(height: footerReserve),
                ],
              ),
            ),
            // The caption and the footer share the reserve at the foot: the
            // caption is a note about the sheet, and a note at the foot of a
            // sheet is where a reader looks for it. It is not a band taken out
            // of the drawing's room.
            pw.Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  measure == null
                      ? paragraph(
                          ctx,
                          lang,
                          _cap(note),
                          _style(f, lang, 6.4, color: muted),
                          maxWidth: paperW - sideMargin * 2,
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
                            maxWidth: paperW - sideMargin * 2,
                          ),
                        ),
                  footer(f, lang),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  /// The room a drawing needs on a sheet, in points, as a floor.
  ///
  /// One number, in one place, used by the sheet that draws and compared by the
  /// test that reads it - the pattern the stair sheet's title block follows and
  /// the pattern the floor itself taught. It was 150 on `deck-main`, came down
  /// to 112 here the first time a sheet did not fit, and went back to 150 when
  /// the sheet was made to fit instead: lowering it hides the overflow and
  /// shrinks the drawing at the same time, and the two faults point the same
  /// way. A sheet that cannot give its drawing this much needs another scale or
  /// another page, not a smaller floor.
  static const double kMinDrawingHeightPt = 150;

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
              pw.Text(
                _s(lang, _cap(subtitle)),
                style: _style(f, lang, 7.6, color: muted),
              ),
            ],
          ),
        ],
      ),
      // The title block's own air, not its words: three gaps came down by six
      // points between them, which is the rest of the twenty-one the Arabic
      // slab sheet was short. Nothing the block says was removed to find it -
      // a smaller title block is a decision, a shorter one is a fault.
      pw.SizedBox(height: 3),
      pw.Text(_s(lang, 'Project'), style: _style(f, lang, 6.6, color: muted)),
      pw.SizedBox(height: 1),
      // A project name in Arabic is shaped and set in the Arabic face: the
      // writer does not join letters, so an unshaped name prints as loose
      // letters in the wrong order.
      // The name starts at the margin its own language reads from. A Latin
      // name in a right-to-left page was laid at the far left of the column,
      // a page away from the label printed over it.
      pw.Container(
        width: double.infinity,
        alignment: DocLang.isArabic(lang) &&
                !projectName.runes.any((c) => c >= 0x0600 && c <= 0x06FF)
            ? pw.Alignment.centerRight
            : pw.Alignment.centerLeft,
        child: pw.Text(
          projectName.isEmpty ? '—' : shapeArabic(projectName),
          style: projectName.runes.any((c) => c >= 0x0600 && c <= 0x06FF)
              ? f.ar(10)
              : f.t(10, weight: pw.FontWeight.bold),
        ),
      ),
      if (isDemo)
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 1),
          child: pw.Text(
            _s(lang, 'demo model, not a project of his'),
            style: _style(f, lang, 7.2, color: muted),
          ),
        ),
      pw.SizedBox(height: 3),
      pw.Container(height: 0.8, color: ink),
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
          pw.Text(
            '${_s(lang, 'Sheet')} $sheetNumber ${_s(lang, 'of')} $sheetCount',
            style: _style(f, lang, 7.8, color: muted),
          ),
        ],
      ),
    ],
  );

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
                // Its own direction, whichever language the sheet is set in: a
                // Latin value left inside the strip's right-to-left context is
                // still a mixed line, and the library embeds it.
                _t(lang, _s(lang, e.$2), _style(f, lang, 7.6)),
              ],
            ),
        ],
      ),
    ),
  );

  /// The paper a sheet of views prints on.
  ///
  /// A sheet of drawings at real scales needs paper that holds them: a 5040 mm
  /// stair run is 168 mm wide at 1:30 and 252 mm at 1:20, and A4's 183 mm of
  /// drawing space takes neither at a scale anyone can read. The same sheet
  /// printed on A4 came out as two pages and then, to fit one, dropped its
  /// views to 1:75 - a drawing that fits the paper by being wrong about its
  /// scale. A sheet of tables and text is the opposite: it is read at a desk
  /// and paginated by rows, so A4 is right for it. The default stays A4; a
  /// sheet of views asks for this.
  static PdfPageFormat get viewSheetPaper => PdfPageFormat.a3.landscape;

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
  static pw.Widget cell(
    ReportFonts f,
    String lang,
    String text,
    double width, {
    bool bold = false,
  }) => pw.SizedBox(
    width: width,
    child: _t(
      lang,
      _s(lang, text),
      _style(f, lang, 7.4, weight: bold ? pw.FontWeight.bold : null),
      align: DocLang.isArabic(lang) ? pw.TextAlign.right : null,
    ),
  );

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

  static pw.Widget row(
    ReportFonts f,
    String lang,
    String label,
    String value,
    String unit,
    String source,
    String tag,
  ) {
    final arabic = DocLang.isArabic(lang);
    final boxes = <pw.Widget>[
      pw.SizedBox(
        // An Arabic label is longer than the English it translates, and at the
        // Latin width it wrapped to two lines and made every row taller: the
        // sheet then needed a second page for its drawing. The column is wider
        // in Arabic and the source column, which is the one with room, gives it.
        width: arabic ? 210 : 176,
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
        child: _t(
          lang,
          _s(lang, _cap(source)),
          _style(f, lang, 7.2, color: muted),
          align: arabic ? pw.TextAlign.right : null,
        ),
      ),
      // The tag is its own column, with a width of its own.
      //
      // A badge that is only as wide as its text competes with the source
      // beside it: on a rebar row with a long source the badge printed on top
      // of it. The row's widths are fixed, and a row whose children add up to
      // more than the page is not wrapped by the pdf writer - it is painted
      // over. A fixed column makes the source's `Expanded` shrink and wrap
      // instead, which is the behaviour the rest of the row already relies on.
      if (tag.isNotEmpty)
        pw.ConstrainedBox(
          // A ceiling, not a width: a short tag takes the width of its own text
          // and a long one wraps at 66. A fixed 66 would take 66 points out of
          // the source column on every row on the sheet, including the rows
          // whose tag is three words.
          constraints: const pw.BoxConstraints(maxWidth: 66),
          child: pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 0.6),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: rule, width: 0.5),
            borderRadius: pw.BorderRadius.circular(1.5),
          ),
          child: _t(
            lang,
            _s(lang, tag),
            _style(f, lang, 6.2, weight: pw.FontWeight.bold, color: muted),
            align: pw.TextAlign.center,
          ),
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
      // His line is Arabic and the pdf writer lays text out left to right, so
      // it goes through the same shaper every other Arabic sentence on the
      // sheet does. Set raw inside a right-to-left Directionality it printed
      // with its letters unjoined and its words in the wrong order: "52022085
      // :دوك — فلخ" instead of his own name.
      if (DocLang.isArabic(lang))
        pw.Text(shapeArabic(Ownership.copyrightAr), style: f.ar(7.2))
      else
        pw.Text(Ownership.developedByEnLatin, style: f.t(6.8, color: muted)),
      // The Latin line, in Latin. [Ownership.developedByEn] follows the
      // reader's language, and in an Arabic build it came back as his Arabic
      // sentence a second time - printed left to right in the Latin face, which
      // laid the words out backwards and turned his own name into a second,
      // unreadable one. A line in a Latin style is a Latin line.
      pw.Text(Ownership.productLine, style: f.t(6.8, color: muted)),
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
