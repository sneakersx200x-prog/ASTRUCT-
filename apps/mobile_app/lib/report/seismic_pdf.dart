// The seismic sheet: the same rows the page shows, printed.
//
// The rows come from lib/seismic_card.dart, so the sheet cannot print a base
// shear without the clause behind it and cannot lose a refusal the screen
// carries. That is the point of building it this way: a sheet that prints
// F_b = 257.47 and drops the nine gates that could have stopped it is the
// defect the seismic page was written to avoid.
//
// Three sheets, not one: the chain with its inputs is the first, the storeys
// and the checks the second, and the assumptions with what the sheet does not
// do the third. Each time the paper was given one sheet fewer than it needed,
// the last section fell off the foot of the page and nothing said so: a section
// that is silently missing reads exactly like a section that had nothing to
// say. The subtitle of the second sheet still promised «limits» while the
// limits had gone, which is how this was found.

import 'dart:math' as math;

import 'package:pdf/widgets.dart' as pw;

import '../seismic_card.dart';
import '../seismic_engine.dart';
import 'arabic_shape.dart';
import 'doc_l10n.dart';
import 'report_fonts.dart';
import 'report_shell.dart';

class SeismicPdfReport {
  const SeismicPdfReport({
    required this.lang,
    required this.projectName,
    required this.revision,
    required this.date,
    required this.isDemo,
    required this.report,
    this.gates = const [],
    this.input,
  });

  /// How many sheets this report prints.
  /// Rows of assumptions one page holds. Fixed, like the storey table's 18: a
  /// page whose content grows until it drops its last row is a page that was
  /// already one row from dropping it, and the seismic sheet was exactly that
  /// on 26 December - two extra notes and the vertical-spectrum row left the
  /// paper without a word.
  static const int kNotesPerPage = 6;

  /// The default for a member whose report is not in hand.
  static const int sheetCount = 3;

  /// The sheets this report needs: the chain, the storeys and checks, then one
  /// page per six assumptions. Counted here and not at the call site, so the
  /// footer's «of N» and the pages themselves cannot disagree.
  static int sheetCountFor(
    SeismicReport report, {
    ReportFonts? fonts,
    pw.Document? doc,
    String lang = 'en',
  }) {
    // The faces are what the measurement needs, and the set is counted before
    // the document exists. `ReportFonts.current` is the instance the app has
    // already loaded; a throwaway document is enough to lay text out in.
    final faces = fonts ?? ReportFonts.current;
    final sheet = doc ?? (faces == null ? null : pw.Document());
    return 2 +
        noteChunksOf(
          report.notes,
          fonts: faces,
          doc: sheet,
          lang: lang,
        ).length +
        1;
  }

  /// The assumptions, six to a page, and the limits section on a page of its
  /// own: a section that shares its page with a growing list is a section that
  /// leaves the paper when the list grows, which is what happened to the
  /// vertical spectrum row on 26 December. One function for the count and for the
  /// pages, so «of N» and the paper cannot disagree - and so a page cannot be
  /// full enough to drop its last row, which is what the sheet did on 26
  /// December when two notes pushed the vertical spectrum off it.
  static List<List<String>> noteChunksOf(
    List<String> notes, {
    ReportFonts? fonts,
    pw.Document? doc,
    String lang = 'en',
  }) {
    // Without the sheet's own faces there is nothing to measure with, and a
    // character count is exactly the estimate that dropped a row: it is short
    // for a note of digits and long for one of narrow letters. The count is
    // kept only for a caller that has no fonts, and every caller that prints
    // the sheet has them.
    if (fonts == null || doc == null) return _chunksByCount(notes);
    final chunks = <List<String>>[];
    var current = <String>[];
    var used = 0.0;
    for (final note in notes) {
      for (final piece in _notePieces(note, fonts, lang, doc)) {
        final h = noteRowHeight(piece, fonts, lang, doc);
        if (current.isNotEmpty && used + h > kNotesBodyHeight) {
          chunks.add(current);
          current = <String>[];
          used = 0;
        }
        current.add(piece);
        used += h;
      }
    }
    if (current.isNotEmpty) chunks.add(current);
    if (chunks.isEmpty) chunks.add(const []);
    return chunks;
  }

  static List<List<String>> _chunksByCount(List<String> notes) {
    final chunks = <List<String>>[];
    var k = 0;
    while (k < notes.length) {
      final take = math.min(kNotesPerPage, notes.length - k);
      chunks.add(notes.sublist(k, k + take));
      k += take;
    }
    if (chunks.isEmpty) chunks.add(const []);
    return chunks;
  }

  /// The width the sheet gives a row's value cell, less the row's own slack.
  static const double kNoteValueWidth = 60;

  /// The air one row adds above and below its tallest cell.
  static const double kNoteRowPadding = 3.2;

  /// The room a notes page has for rows: the page box, less the block every
  /// sheet of this report carries (title, meta strip, caption, footer) and the
  /// section heading above the rows. Measured against the page box by
  /// `seismic_sheet_pagination_test`, which draws the sheet and checks that no
  /// word left it.
  static const double kNotesBodyHeight = 520;

  /// The height one assumption's row takes on the sheet, measured with the
  /// sheet's own face at the width its value cell is given. A 386-character
  /// note is 240 pt tall in that cell, and six of them were never going to fit.
  static double noteRowHeight(
    String note,
    ReportFonts fonts,
    String lang,
    pw.Document doc,
  ) {
    final arabic = DocLang.isArabic(lang);
    final style = arabic
        ? fonts.ar(8 * 0.80)
        : fonts.t(8, weight: pw.FontWeight.bold);
    final ctx = pw.Context(document: doc.document);
    final widget = pw.Theme(
      data: pw.ThemeData.base(),
      child: pw.Text(
        note,
        style: style,
        textDirection: arabic ? pw.TextDirection.rtl : null,
      ),
    );
    widget.layout(ctx, const pw.BoxConstraints(maxWidth: kNoteValueWidth));
    final measured = widget.box?.height ?? 0;
    return measured + (arabic ? 0 : kNoteRowPadding);
  }

  /// A note longer than one page is split here, on its own words, rather than
  /// pushed whole onto a page it cannot fit and taken off the paper in silence.
  /// Each piece is marked «(1/2)» so a reader knows the sentence continues.
  static List<String> _notePieces(
    String note,
    ReportFonts fonts,
    String lang,
    pw.Document doc,
  ) {
    if (noteRowHeight(note, fonts, lang, doc) <= kNotesBodyHeight) {
      return [note];
    }
    final words = note.split(' ');
    final pieces = <String>[];
    var buffer = StringBuffer();
    for (final word in words) {
      final next = buffer.isEmpty ? word : '$buffer $word';
      if (buffer.isNotEmpty &&
          noteRowHeight(next, fonts, lang, doc) > kNotesBodyHeight) {
        pieces.add(buffer.toString());
        buffer = StringBuffer(word);
      } else {
        buffer = StringBuffer(next);
      }
    }
    if (buffer.isNotEmpty) pieces.add(buffer.toString());
    if (pieces.length < 2) return pieces;
    return [
      for (var i = 0; i < pieces.length; i++)
        '${pieces[i]} (${i + 1}/${pieces.length})',
    ];
  }


  final String lang;
  final String projectName;
  final String revision;
  final DateTime date;
  final bool isDemo;
  final SeismicReport report;

  /// The questions the screen asks that the engine cannot: the period's
  /// source, and a storey row left half entered. They travel with the sheet,
  /// because on the screen they are what stands between him and a number.
  final List<SeismicGate> gates;

  /// What was typed into the page. The sheet prints it under the chain, so a
  /// reviewer can check the numbers above against the entry that produced
  /// them: a sheet that prints S_d without the soil class that set it is a
  /// sheet nobody can check. Null when the report is built without it, and
  /// then the section is left out rather than printed empty.
  final SeismicInput? input;

  List<(String, String)> _meta() {
    final v = report.values;
    return [
      ('F_b', v == null ? '-' : '${v.baseShearKN.toStringAsFixed(2)} kN'),
      ('S_d', v == null ? '-' : '${v.sdG.toStringAsFixed(4)} g'),
      ('T₁', v == null ? '-' : '${v.periodS.toStringAsFixed(4)} s'),
      ('θ', v == null ? '-' : v.thetaMax.toStringAsFixed(3)),
      ('R', v == null ? '-' : v.r.toStringAsFixed(2)),
      ('R_f', v == null ? '-' : v.foundationR.toStringAsFixed(2)),
      (
        'State',
        gates.isNotEmpty
            ? 'NOT COMPUTED, ${gates.length} open'
            : (report.status == SeismicStatus.failed
                  ? 'A CHECK FAILS'
                  : 'COMPUTED'),
      ),
    ];
  }

  /// The entry, as rows. The screen shows these as its own fields; on paper
  /// they are a table, because a printed answer without its entry cannot be
  /// reviewed. Each row keeps the clause that asks for the value, so a reader
  /// can go to the chapter for the table it came from.
  List<SeismicRow> _inputRows() {
    final i = input;
    if (i == null) return const [];
    final soil = i.soil;
    final imp = i.importance;
    final type = i.spectralType;
    final duct = i.ductility;
    final heights = i.storeys.map((s) => s.heightM).toSet();
    final storeys = i.storeys.isEmpty
        ? '-'
        : heights.length == 1
        ? '${i.storeys.length} x ${heights.first.toStringAsFixed(2)} m'
        : '${i.storeys.length} storeys';
    final l = i.planLengthM;
    final b = i.planWidthM;
    return [
      SeismicRow(
        label: 'The place',
        value: i.place ?? 'read from the map',
        source: i.place == null ? 'ECP 201 · Figure 8-1 p.118' : 'ECP 201 · Table (8-2-b) p.119',
      ),
      SeismicRow(
        label: 'The soil class',
        value: soil == null ? '-' : soil.name.toUpperCase(),
        source: 'ECP 201 · Table (8-3) p.123',
      ),
      SeismicRow(
        label: 'The importance group',
        value: imp == null ? '-' : const ['I', 'II', 'III', 'IV'][imp.index],
        source: 'ECP 201 · Table (8-9) p.149',
      ),
      SeismicRow(
        label: 'The spectral type',
        value: type == null
            ? '-'
            : (type == SpectralType.type1 ? '(1)' : '(2)'),
        source: 'ECP 201 · 8-4-2-1-3 p.120',
      ),
      SeismicRow(
        label: 'The ductility',
        value: duct == null
            ? '-'
            : switch (duct) {
                DuctilityLevel.adequate => 'adequate',
                DuctilityLevel.limited => 'limited',
                DuctilityLevel.belowLimited => 'below limited',
              },
        source: 'ECP 201 · Table (8-8) p.155',
      ),
      SeismicRow(label: 'The storeys', value: storeys, source: 'ECP 201 · 8-7-1 p.134'),
      SeismicRow(
        label: 'The plan',
        value: l == null || b == null
            ? '-'
            : 'L ${l.toStringAsFixed(1)} x B ${b.toStringAsFixed(1)} m',
        source: 'ECP 201 · eq (8-15) p.135 and 8-8-2-6 p.152',
      ),
      SeismicRow(
        label: 'The period from',
        value: i.periodSource == PeriodSource.codeFormula
            ? 'the code formula'
            : 'the analysis',
        source: 'ECP 201 · annex 8-B p.156 and 8-4-2-6 p.126',
      ),
    ];
  }

  /// The two sheets of this member: the numbers, then what the run concluded
  /// and what it does not carry. Two, not three: a sheet with six storey rows
  /// and three checks on it was four-fifths white, and a page that is mostly
  /// white reads as a page that failed to fill.
  List<pw.Page> pages(
    ReportFonts f,
    pw.Document doc, {
    int firstSheet = 1,
    int sheetCount = 3,
  }) {
    final v = report.values;
    // The sheet prints the R the engine used, which is 4.25 while the
    // detailing of the grade is not in the build (6-8-2-1). The detailing list
    // itself is on the screen and not on this sheet yet: the sheet has two
    // pages and its second one is already full, and a page that silently drops
    // its last rows is worse than a page that does not claim them.
    final limits = seismicLimitRows(t: (s) => s);

    // The screen wraps every Latin run in an isolate pair so the bidi
    // algorithm cannot reorder it. Neither report font has those code points,
    // so on paper they would print as boxes; they are formatting, not text.
    String paper(String s) => shapeArabic(
      s
          .replaceAll('\u2066', '')
          .replaceAll('\u2067', '')
          .replaceAll('\u2068', '')
          .replaceAll('\u2069', '')
          .replaceAll('\u200e', '')
          .replaceAll('\u200f', ''),
    );

    pw.Widget rowOf(SeismicRow r) => ReportShell.row(
      f,
      lang,
      paper(r.label),
      paper(r.value),
      '',
      [r.source, r.note].where((x) => x.isNotEmpty).map(paper).join('  ·  '),
      seismicTagOf(r),
    );

    // The assumptions, six to a page. A chunk that is empty still makes one
    // page: the limits section has to live somewhere.
    final noteChunks = noteChunksOf(
      report.notes,
      fonts: f,
      doc: doc,
      lang: lang,
    );
    final totalSheets = 2 + noteChunks.length + 1;

    final numbers = v == null
        ? seismicGateRows(gates, t: (s) => s)
        : seismicChainRows(report, t: (s) => s);

    return [
      ReportShell.page(
        sheetNumber: firstSheet,
        sheetCount: sheetCount,
        f: f,
        lang: lang,
        member: 'Seismic',
        subtitle: 'ECP 201-2012 · chapter 8 · the zone to the base shear and the storey forces',
        projectName: projectName,
        revision: revision,
        date: date,
        isDemo: isDemo,
        documentTitle: 'Seismic',
        showDrawing: false,
        drawing: (height) => pw.SizedBox(),
        meta: _meta(),
        note:
            'Every line names the clause and the page it came from in ECP 201 '
            '(2012) chapter 8. A missing input is printed where the number '
            'would have been, with the clause that asks for it, and nothing '
            'under it was filled in with a plausible number.',
        flow: [
          ReportShell.section(f, lang, 'THE CHAIN', [
            for (final r in numbers) rowOf(r),
          ]),
          if (_inputRows().isNotEmpty)
            ReportShell.section(f, lang, 'THE INPUTS', [
              for (final r in _inputRows()) rowOf(r),
            ]),
        ],
      ),
      ReportShell.page(
        sheetNumber: firstSheet + 1,
        sheetCount: sheetCount,
        f: f,
        lang: lang,
        member: 'Seismic (storeys and checks)',
        subtitle: 'ECP 201-2012 · chapter 8 · the storey forces, the checks, and what is not carried',
        projectName: projectName,
        revision: revision,
        date: date,
        isDemo: isDemo,
        documentTitle: 'Seismic',
        showDrawing: false,
        drawing: (height) => pw.SizedBox(),
        meta: _meta(),
        note:
            'Storey forces top down, one line per storey; each check carries '
            'the limit the chapter states, and every gap is named.',
        flow: [
          if (v != null)
            ReportShell.section(f, lang, 'THE STOREYS', [
              for (final r in seismicStoreyTableRows(report, t: (s) => s))
                rowOf(r),
            ]),
          if (report.checks.isNotEmpty) ...[
            pw.SizedBox(height: 8),
            ReportShell.section(f, lang, 'THE CHECKS', [
              // The verdict and the description are both Latin here: a line
              // that mixes Arabic with a Latin symbol is a line the PDF writer
              // jumbles, and the check description is the one that carries the
              // numbers he checks.
              for (final r in seismicCheckRows(
                report,
                t: (s) => s,
                latinNote: true,
              ))
                rowOf(r),
            ]),
          ],
        ],
      ),
      // The assumptions page, and as many more as the notes need. The limits
      // ride on the last one: a page of six notes and a page of limits is a
      // page that is not three-quarters white.
      for (var i = 0; i < noteChunks.length; i++)
        ReportShell.page(
          sheetNumber: firstSheet + 2 + i,
          sheetCount: totalSheets,
          f: f,
          lang: lang,
          member: i == 0
              ? 'Seismic (assumptions and limits)'
              : 'Seismic (assumptions, continued)',
          subtitle: 'ECP 201-2012 · chapter 8 · what the numbers assume and what is not carried',
          projectName: projectName,
          revision: revision,
          date: date,
          isDemo: isDemo,
          documentTitle: 'Seismic',
          showDrawing: false,
          drawing: (height) => pw.SizedBox(),
          meta: _meta(),
          note:
              'Every assumption the calculation made, said out loud, and every '
              'part of the chapter this sheet does not carry - each with the '
              'clause and page it would have come from.',
          flow: [
            if (noteChunks[i].isNotEmpty) ...[
              ReportShell.section(f, lang, 'ASSUMPTIONS ON THE RECORD', [
                for (final n in noteChunks[i])
                  ReportShell.row(f, lang, 'Note', paper(n), '', '', 'REVIEW'),
              ]),
              pw.SizedBox(height: 8),
            ],
          ],
        ),
      // The limits, on their own page, so no list can push them off.
      ReportShell.page(
          sheetNumber: firstSheet + 2 + noteChunks.length,
          sheetCount: totalSheets,
          f: f,
          lang: lang,
          member: 'Seismic (what this sheet does not do)',
          subtitle: 'ECP 201-2012 · chapter 8 · what the numbers assume and what is not carried',
          projectName: projectName,
          revision: revision,
          date: date,
          isDemo: isDemo,
          documentTitle: 'Seismic',
          showDrawing: false,
          drawing: (height) => pw.SizedBox(),
          meta: _meta(),
          note: 'Every part of the chapter this sheet does not carry, with the clause and page it would have come from.',
          flow: [
              ReportShell.section(f, lang, 'WHAT THIS SHEET DOES NOT DO', [
                for (final r in limits) rowOf(r),
                // The language, said out loud on the paper: this sheet prints
                // its own words in English because the PDF writer shapes Arabic
                // letter by letter and is not a bidi engine.
                ReportShell.row(
                  f,
                  lang,
                  "The sheet's language",
                  '',
                  '',
                  'A sheet is set in one language from top to bottom, the one '
                      'the document was given, so no line is half of each. The '
                      'screen follows the interface language and the sheet does '
                      'not: they are two choices and either can be the other.',
                  'REVIEW',
                ),
              ]),
          ],
        ),
    ];
  }
}
