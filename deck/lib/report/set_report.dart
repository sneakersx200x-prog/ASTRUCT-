import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../engine/input/project/project.dart';
import 'doc_digits.dart';
import 'doc_l10n.dart';
import 'identity.dart';
import 'arabic_shape.dart';
import 'report_fonts.dart';

/// One member of a report set: the element it is about and the sheets it takes.
///
/// A member does not know how many sheets it takes until it is laid out - a
/// flowing table splits over as many pages as its rows need - so [pages] is
/// asked twice: once into a throwaway document to count, and once for the file.
/// Counting `addPage` calls counts members, not pages, which is how a cover
/// came to say nine over a file of ten.
class SetMember {
  const SetMember({
    required this.title,
    required this.subtitle,
    required this.pages,
    this.absent = false,
    this.reason = '',
  });

  /// What the member is called in the index: `Slab`, `Beam`, `Column`.
  final String title;

  /// The element it is about: `S1`, `B2`, or the panel's own name.
  final String subtitle;

  /// The sheets, given the fonts and the page number each one is on.
  final List<pw.Page> Function(ReportFonts fonts, int firstPage, int sheetCount)
  pages;

  /// Why the member is not in the set, when it is not: the keys the project
  /// does not hold. The index prints it, because a cover that says "not
  /// computed" over a module the engineer entered is a cover that lost his work.
  final String reason;

  /// A member with no computed result is named in the index and takes no sheet:
  /// a set that silently leaves the column out reads as a set that has no
  /// column.
  final bool absent;
}

/// The whole report: one document, a cover that is also an index, and the
/// member sheets in the order the engineer reads them.
///
/// This is the piece that turns a pile of single-sheet builders into "the
/// report". Without it every element is its own file and the engineer assembles
/// the set by hand - which is what he was doing, and why he says the report does
/// not come out.
class SetReport {
  SetReport({
    required this.lang,
    required this.project,
    required this.members,
    this.title = '',
    this.revision = 'A',
    this.date,
    this.isDemo = false,
    this.compress = true,
  });

  final String lang;
  final Project project;
  final List<SetMember> members;

  /// The title the cover prints, or empty for the default.
  ///
  /// The default is the dictionary's, not a literal here: a cover printed from
  /// a default string is a cover that stays English on an Arabic set.
  final String title;

  /// The title in the set's own language.
  String get titleText => title.isEmpty ? docTr(lang, 'Design report') : title;
  final String revision;
  final DateTime? date;
  final bool isDemo;
  final bool compress;

  /// The document information the file is stamped with.
  ///
  /// The name is [Ownership.developedByEnLatin]'s, not a second spelling of it:
  /// this file had `Mamoud` where the credit line says `Mamdouh`, and a name
  /// spelled wrong on a report an engineer signs is the kind of small
  /// carelessness the whole sheet is judged by. One writer for the name.
  static String get author => Ownership.developedByEnLatin;
  static const String creator = kAppName;

  /// The set a project's own numbers make: a member for each element that has a
  /// computed result, and a named line for each one that does not.
  ///
  /// This is what makes the report one button instead of four screens. A member
  /// that was not computed is kept in the index with `absent: true` rather than
  /// dropped - a set that silently leaves the column out reads as a set that has
  /// no column - and a project with nothing computed is refused by name instead
  /// of producing an empty document that looks like a report.
  static SetReport forProject(
    Project project, {
    required List<SetMember> Function(Project project) members,
    String lang = 'en',
    String title = '',
    String revision = 'A',
    DateTime? date,
    bool isDemo = false,
    bool compress = true,
  }) {
    final List<SetMember> built = members(project);
    if (built.every((SetMember m) => m.absent)) {
      throw SetReportEmpty(
        docTrf(
          lang,
          'Nothing is computed for "{0}", so there is no report to make: the '
          'set would be a cover over no sheets.',
          <String>[project.name],
        ),
      );
    }
    return SetReport(
      lang: lang,
      project: project,
      members: built,
      title: title,
      revision: revision,
      date: date,
      isDemo: isDemo,
      compress: compress,
    );
  }

  /// How many sheets each member really takes, once [build] has laid them out.
  List<int>? _printed;

  /// The number of drawing sheets the set will have.
  ///
  /// The cover is the index, not a sheet: it used to count itself, so a file of
  /// a cover and one sheet said "2 sheets" on the cover, numbered that sheet 2
  /// in the index, and printed "1 of 1" in the sheet's own title block - one
  /// file, two numbers. The title block is the document the reviewer reads and
  /// the number a site instruction names, so the drawing sheets are what the
  /// set counts.
  /// The pages the printed set holds, the cover included.
  ///
  /// This is the number a reader checks against the paper in his hand: a file
  /// of four pages that says three makes him count the sheets and distrust the
  /// whole report. It used to count the drawing sheets alone - the cover was
  /// left out and the title blocks said "1 of 3" on a four-page set - and the
  /// comment that justified it was the source of the confusion, not a rule.
  int get sheetCount {
    final List<int>? printed = _printed;
    if (printed != null) {
      return 1 + printed.fold<int>(0, (int a, int b) => a + b);
    }
    return 1 +
        members.fold<int>(0, (int a, SetMember m) => a + (m.absent ? 0 : 1));
  }

  /// The drawing sheets alone, which is what a site instruction names.
  ///
  /// Kept apart from [sheetCount] on purpose: one number is the paper, the
  /// other is the work. A reader asking "how many sheets of drawing" gets this
  /// one; a reader counting pages of the file gets the other.
  int get drawingSheetCount {
    final List<int>? printed = _printed;
    if (printed != null) return printed.fold<int>(0, (int a, int b) => a + b);
    return members.fold<int>(0, (int a, SetMember m) => a + (m.absent ? 0 : 1));
  }

  Future<List<int>> build() async {
    final ReportFonts f = await ReportFonts.load();
    final pw.Document doc = pw.Document(
      theme: f.theme(),
      compress: compress,
      title: '${titleText} — ${project.name}',
      author: author,
      subject: '$creator design report',
      creator: creator,
      producer: creator,
    );
    // Laid out once into a throwaway document to find how many pages each
    // member takes. The same builder runs again for the real document, so this
    // measures the same code instead of estimating it.
    final List<int> printed = <int>[];
    for (final SetMember m in members) {
      if (m.absent) {
        printed.add(0);
        continue;
      }
      // Counted as the pages are built, not read back out of a saved PDF with
      // a regular expression: the expression missed a page on the real
      // documents - four pages read as three - and a number taken with a tool
      // known to miscount is a number nobody should trust.
      // `pages(...)` builds the sheets when it is called, so its length is the
      // count: the loop that used to wrap it counted the same list and threw
      // the page away, which is a warning that says the reader cannot tell what
      // the loop was for.
      printed.add(m.pages(f, 1, 1).length);
    }
    _printed = printed;
    final int total = sheetCount;
    // Where each member starts, so the cover is an index and not a list of
    // names: a man looking for the column sheet should not have to page through
    // thirty sheets to find it.
    final List<int> firstPage = <int>[];
    int p = 1;
    for (int i = 0; i < members.length; i++) {
      firstPage.add(p);
      p += printed[i];
    }
    doc.addPage(_cover(f, total, firstPage));
    for (int i = 0; i < members.length; i++) {
      final SetMember m = members[i];
      if (m.absent) continue;
      for (final pw.Page page in m.pages(f, firstPage[i], total)) {
        doc.addPage(page);
      }
    }
    return doc.save();
  }

  /// The cover: who it is for, what is in it, and where each part starts.
  pw.Page _cover(ReportFonts f, int total, List<int> firstPage) {
    final PdfPageFormat paper = PdfPageFormat.a4.landscape;
    final List<pw.Widget> rows = <pw.Widget>[];
    for (int i = 0; i < members.length; i++) {
      final SetMember m = members[i];
      rows.add(
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(vertical: 3),
          child: pw.Row(
            children: <pw.Widget>[
              pw.SizedBox(
                width: 150,
                child: pw.Text(
                  // A member with no pages has no page number. It used to print
                  // the number of the member above it, so the cover claimed a
                  // page the file does not hold and two members shared one
                  // number. A dash says the member is named and not printed.
                  m.absent ? '—' : docNumber(lang, '${firstPage[i]}'),
                  style: _coverStyle(f, 10),
                ),
              ),
              pw.Expanded(
                child: pw.Text(
                  // The reason prints whether the member is absent or refused:
                  // both are members the file cannot print in full, and a row
                  // that names a member with no word about it sends the reader
                  // to a page that says something the index did not.
                  m.absent || m.reason.isNotEmpty
                      ? '${m.title} — ${m.reason.isEmpty ? docTr(lang, 'not computed') : m.reason}'
                      : m.title,
                  style: _coverStyle(
                    f,
                    10,
                    color: m.absent ? PdfColors.grey600 : PdfColors.black,
                  ),
                ),
              ),
              pw.SizedBox(width: 240, child: _subtitle(f, m.subtitle)),
            ],
          ),
        ),
      );
    }
    return pw.Page(
      pageFormat: paper,
      build: (pw.Context ctx) => pw.Padding(
        padding: const pw.EdgeInsets.all(28),
        child: DocLang.isArabic(lang)
            ? pw.Directionality(
                textDirection: pw.TextDirection.rtl,
                child: _coverBody(f, total, rows),
              )
            : _coverBody(f, total, rows),
      ),
    );
  }

  /// The cover's own style. Arabic text set in the Latin face came out as
  /// boxes: the cover was the one writer that never asked the Arabic face for
  /// its letters, and a title in boxes is a cover nobody can hand over.
  pw.TextStyle _coverStyle(
    ReportFonts f,
    double size, {
    bool bold = false,
    PdfColor? color,
  }) => DocLang.isArabic(lang)
      ? f.ar(size, color: color)
      : f.t(size, color: color, weight: bold ? pw.FontWeight.bold : null);

  /// The element's own line on the index: the project's name and the plate's
  /// id, each in its own direction.
  ///
  /// Written as one string it came out `1S` for `S1`: the pdf library lays a
  /// Latin run inside a right-to-left paragraph in the paragraph's direction,
  /// so the id printed backwards on an Arabic cover. A run per box cannot be
  /// mixed, and the id keeps its own order.
  pw.Widget _subtitle(ReportFonts f, String text) {
    final List<String> parts = text.split(' · ');
    return pw.Row(
      mainAxisSize: pw.MainAxisSize.min,
      children: <pw.Widget>[
        for (int i = 0; i < parts.length; i++) ...<pw.Widget>[
          if (i > 0) pw.Text(' · ', style: _coverStyle(f, 9)),
          pw.Directionality(
            textDirection: RegExp(r'[\u0600-\u06FF]').hasMatch(parts[i])
                ? pw.TextDirection.rtl
                : pw.TextDirection.ltr,
            child: pw.Text(parts[i], style: _coverStyle(f, 9)),
          ),
        ],
      ],
    );
  }

  /// A cover line whose runs are not all one direction, one box per run.
  ///
  /// "2 sheets · revision A" written as one string printed its numbers in the
  /// paragraph's direction on an Arabic cover. A box per run cannot be
  /// reordered: the row is left to right and, on an Arabic cover, is filled
  /// from the right.
  pw.Widget _coverRuns(ReportFonts f, List<String> runs, {PdfColor? color}) {
    final List<pw.Widget> boxes = <pw.Widget>[];
    for (int i = 0; i < runs.length; i++) {
      // A space inside a run is laid in that run's own direction and lands on
      // the wrong side: "2ورقة" for "2 ورقة". The gap is a box, not a space.
      if (i > 0) boxes.add(pw.SizedBox(width: 3));
      boxes.add(
        pw.Directionality(
          textDirection: RegExp(r'[\u0600-\u06FF]').hasMatch(runs[i])
              ? pw.TextDirection.rtl
              : pw.TextDirection.ltr,
          child: pw.Text(runs[i], style: _coverStyle(f, 9, color: color)),
        ),
      );
    }
    return pw.Directionality(
      textDirection: DocLang.isArabic(lang)
          ? pw.TextDirection.rtl
          : pw.TextDirection.ltr,
      child: pw.Row(mainAxisSize: pw.MainAxisSize.min, children: boxes),
    );
  }

  /// Whether a string carries Arabic letters, so it is shaped and set in the
  /// Arabic face.
  static bool _hasArabic(String s) =>
      s.runes.any((int c) => c >= 0x0600 && c <= 0x06FF);

  /// The cover's column: title, project, the sheet line, and the index.
  ///
  /// Pulled out of [pw.Page.build] so the Arabic cover can wrap it in a
  /// direction without a second copy of the layout: two copies of a cover are
  /// two covers that drift.
  pw.Widget _coverBody(ReportFonts f, int total, List<pw.Widget> rows) =>
      pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: <pw.Widget>[
          pw.Text(titleText, style: _coverStyle(f, 22, bold: true)),
          pw.SizedBox(height: 4),
          // The project's name is the engineer's own text, and an Arabic
          // name has to be shaped before it is set: the writer does not join
          // letters, so an unshaped name prints as loose letters in the wrong
          // order - the mirror image of his building's name on the first page
          // a reader sees. The sheet's own header has shaped it since it was
          // written; this cover never did, which is why the same name printed
          // correctly on page two and backwards here.
          // Left to right in both cases, and that is the point: an Arabic
          // string is already in visual order once it is shaped, and a
          // right-to-left box over a visual-order string reverses it a second
          // time. The sheet's own header has always done exactly this - shape,
          // then set it in a left-to-right run - which is why the same name
          // reads correctly on page two and backwards on this one.
          pw.Directionality(
            textDirection: pw.TextDirection.ltr,
            child: pw.Text(
              _hasArabic(project.name)
                  ? shapeArabic(project.name)
                  : project.name,
              style: _hasArabic(project.name) ? f.ar(13) : _coverStyle(f, 13),
            ),
          ),
          pw.SizedBox(height: 2),
          // One box per run, for the reason the sheet line gives: the two
          // numbers and the revision letter are Latin runs, and a Latin run
          // inside an Arabic paragraph is laid in the paragraph's direction.
          _coverRuns(f, <String>[
            '$total',
            docSheets(lang, total),
            '·',
            docTr(lang, 'revision'),
            revision,
            if (isDemo) '·',
            if (isDemo) docTr(lang, 'demo'),
          ], color: PdfColors.grey700),
          pw.SizedBox(height: 16),
          pw.Divider(),
          ...rows,
          pw.Divider(),
          pw.Spacer(),
          if (DocLang.isArabic(lang))
            pw.Text(
              '${Ownership.copyrightArText} '
              '${Ownership.copyrightArCode}',
              style: f.ar(8),
            )
          else
            pw.Text(author, style: _coverStyle(f, 9)),
        ],
      );
}

/// Thrown when a project has nothing computed. A cover over no sheets is not a
/// report, and handing one out says the work was done.
class SetReportEmpty implements Exception {
  SetReportEmpty(this.message);
  final String message;

  @override
  String toString() => message;
}
