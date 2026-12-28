// The seismic sheet: the engine's own rows, on paper.
//
// The rows come from `seismicRows` and nowhere else, so the sheet, the screen
// and the card print the same numbers in the same order. The sheet does not
// recompute anything and does not drop a row that has no number: a gate the run
// never reached prints as not reached, and a refusal prints with the clause
// that refused. A sheet that printed only the numbers would be the plausible
// page this module exists to avoid.
import 'dart:math' as math;

import 'package:pdf/widgets.dart' as pw;

import '../engine/design/seismic/seismic_engine.dart';
import '../engine/input/project/project.dart';
import '../engine/results/seismic_rows.dart';
import 'doc_l10n.dart';
import 'report_fonts.dart';
import 'report_shell.dart';

/// The seismic action sheet, written from [SeismicReport].
class SeismicSheet {
  SeismicSheet({
    required this.lang,
    required this.project,
    required this.report,
    required this.member,
    this.revision = 'A',
    this.isDemo = false,
    this.date,
    this.sheetNumber = 1,
    this.sheetCount = 1,
  });

  final String lang;

  /// The project the sheet reports on. The writer takes the project and not a
  /// name: a sheet that names the wrong building is filed against it.
  final Project project;

  final SeismicReport report;
  final String member;
  final String revision;
  final bool isDemo;
  final DateTime? date;
  final int sheetNumber;
  final int sheetCount;

  String get projectName => project.name;

  /// The most rows one page takes, notes and all.
  ///
  /// The shell refuses a flow that runs past the foot rather than printing it
  /// clipped, so the sheet paginates itself: the same rows take the same number
  /// of pages in either language, because the count is a number of rows and not
  /// a height, and sheet 3 means sheet 3 in both sets.
  static const int rowsPerPage = 12;

  List<pw.Page> pages(ReportFonts f) {
    final List<SeismicRow> rows = seismicRows(report);
    final List<List<SeismicRow>> chunks = <List<SeismicRow>>[
      for (int i = 0; i < rows.length; i += rowsPerPage)
        rows.sublist(i, math.min(i + rowsPerPage, rows.length)),
    ];
    final int count = chunks.isEmpty ? 1 : chunks.length;
    return <pw.Page>[
      for (int i = 0; i < count; i++)
        _page(
          f,
          chunks.isEmpty ? const <SeismicRow>[] : chunks[i],
          i + 1,
          count,
        ),
    ];
  }

  pw.Page _page(
    ReportFonts f,
    List<SeismicRow> rows,
    int number,
    int count,
  ) {
    final List<pw.Widget> flow = <pw.Widget>[
      ReportShell.heading(
        f,
        lang,
        docTr(lang, 'The answer, the chain, and every gate'),
      ),
      pw.SizedBox(height: 2),
      for (final SeismicRow r in rows) ...<pw.Widget>[
        ReportShell.row(f, lang, r.label, r.value, '', r.source, ''),
        if (r.noteIn(lang) != null)
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 1, bottom: 4),
            child: pw.Text(
              docTrf(lang, r.noteIn(lang)!, r.args),
              style: f.t(7, color: ReportShell.muted),
            ),
          ),
      ],
    ];
    return ReportShell.page(
      f: f,
      lang: lang,
      member: docTr(lang, member),
      subtitle: docTr(
        lang,
        'ECP 203-2025 · chapter 8 · the seismic action and the ductility the '
        'frame is designed to',
      ),
      projectName: projectName,
      revision: revision,
      date: date ?? DateTime.now(),
      isDemo: isDemo,
      // The title block already prints the revision and the date, and the
      // sheet's number is set at the top corner: a meta strip repeating them
      // printed the same two facts twice on the first render.
      meta: const <(String, String)>[],
      flow: flow,
      // A sheet that is all rows has nothing to draw, and says so rather than
      // printing an empty DRAWING heading over a blank box.
      showDrawing: false,
      drawing: (double height) => pw.SizedBox.shrink(),
      note: docTr(
        lang,
        'Every row carries the clause and the printed page it came from. A row '
        'with no number says which of the reasons it is: a question nobody has '
        'answered, a run that stopped above it, a refusal by the chapter, or a '
        'part of the chapter this build does not carry.',
      ),
      documentTitle: member,
      sheetNumber: number,
      sheetCount: count,
    );
  }
}
