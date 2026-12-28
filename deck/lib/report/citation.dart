// Where a number on a sheet came from.
//
// A row that prints a number and says nothing about where it came from is a
// number a reader has to take on trust. The column says one of five things, and
// it says which: the code clause (with the printed page and the PDF page, which
// are two different numbers and a reader needs both), the project's own sheet,
// this app's own computation, an engineering judgement, or nothing - and
// "nothing" is a dash, because a blank reads as "no source needed" and a dash
// reads as "not established", which is the truth.
import 'doc_l10n.dart';

enum SourceKind {
  /// A clause of the code.
  code,

  /// A cell of the project's own workbook.
  sheet,

  /// This app's own computation, from the engine.
  engine,

  /// A choice a person made, and the sheet says so rather than dressing it up
  /// as a clause.
  judgement,

  /// Nobody established where it came from. Printed as a dash.
  unknown,
}

/// A source, as the row prints it.
class Citation {
  /// A citation built from its parts, for a caller that holds a kind and a
  /// detail rather than one of the named shapes below.
  const Citation({
    required this.kind,
    this.clause = '',
    this.detail = '',
    this.printedPage,
    this.pdfPage,
  });

  const Citation.code({
    required this.clause,
    this.printedPage,
    this.pdfPage,
  })  : kind = SourceKind.code,
        detail = '';

  const Citation.sheet(this.detail)
      : kind = SourceKind.sheet,
        clause = '',
        printedPage = null,
        pdfPage = null;

  const Citation.engine(this.detail)
      : kind = SourceKind.engine,
        clause = '',
        printedPage = null,
        pdfPage = null;

  const Citation.judgement([this.detail = ''])
      : kind = SourceKind.judgement,
        clause = '',
        printedPage = null,
        pdfPage = null;

  const Citation.unknown()
      : kind = SourceKind.unknown,
        clause = '',
        detail = '',
        printedPage = null,
        pdfPage = null;

  final SourceKind kind;
  final String clause;
  final String detail;

  /// The page as the code prints it, and the page of the PDF file, when the two
  /// are known: the printed page is what an engineer looks up, the PDF page is
  /// what gets him there.
  final String? printedPage;
  final String? pdfPage;

  /// The column as the sheet prints it, in the sheet's own language.
  String forLang(String lang) {
    // The detail is a sentence of its own and goes through the dictionary
    // before it is put inside the frame: 'engine · inputs' with 'inputs'
    // untranslated is an English word on an Arabic sheet.
    // TODO(sheet-sources): the source prose of the beam, column and footing
    // sheets is not in the dictionary yet; the slab's is. Until it is, the
    // detail prints as the sheet wrote it and label_scan.py lists it.
    // A detail the dictionary has is printed in the sheet's language; one it
    // does not have is printed as the sheet wrote it, and label_scan.py lists
    // it. The guard's throw is for a sentence a writer hands in, not for a
    // fragment of a citation, so the lookup here is direct.
    // The sentence is put into the sheet's language, not into Arabic: the
    // lookup is Arabic-only, and an English sheet whose source column was
    // translated printed twelve Arabic cells beside its English rows.
    final String d = detail.isEmpty
        ? ''
        : (DocLang.isArabic(lang) ? (docSentenceArabic(detail) ?? detail) : detail);
    return switch (kind) {
        SourceKind.code => printedPage == null
            ? docTrf(lang, 'ECP · cl. {0}', [clause])
            : pdfPage == null
                ? docTrf(lang, 'ECP · cl. {0} · printed {1}',
                    [clause, printedPage!])
                : docTrf(lang, 'ECP · cl. {0} · printed {1} (PDF {2})',
                    [clause, printedPage!, pdfPage!]),
        SourceKind.sheet =>
          d.isEmpty ? docTr(lang, 'sheet') : docTrf(lang, 'sheet · {0}', [d]),
        // The app's own computation is the baseline and is not marked: the
        // marks are for what is not this app's own - a clause, a cell of the
        // project's sheet, a judgement, or nothing. A marker on every row is a
        // column of markers, and the row grows until the drawing has no room.
        SourceKind.engine => d,
        SourceKind.judgement => d.isEmpty
            ? docTr(lang, 'engineering judgement')
            : docTrf(lang, 'engineering judgement · {0}', [d]),
        SourceKind.unknown => '—',
      };
  }
}
