import 'package:pdf/widgets.dart' as pw;

import '../engine/input/project/project.dart';
import 'doc_l10n.dart';
import 'report_fonts.dart';
import 'report_shell.dart';

/// One element the app does not design, and the clause that says who does.
///
/// The difference this page exists for: "not computed" is a gap in this build,
/// and "outside the app's scope" is a limit of the model. The first is work that
/// will arrive; the second is work the engineer must do himself, and a sheet
/// that stays silent about it lets him hand over a set with a coupling beam
/// nobody designed. The engine already says it to itself
/// (`walls_engine.dart`: "each wall is designed on its own"); the engineer reads
/// the report, so the sentence has to be on the report.
class OutOfScopeItem {
  const OutOfScopeItem({
    required this.element,
    required this.clause,
    required this.page,
    required this.why,
  });

  /// The element, as the sheet names it. A key in the dictionary, so an Arabic
  /// set prints an Arabic name.
  final String element;

  /// The clause that governs it, and the page of the code print.
  ///
  /// Both pages the clause is printed on, because it is printed on two: the
  /// clause and figure 6-44 on p.6-93, its items ج and د on p.6-94. The
  /// engines cite it the same way - `SourceRef.code('6-8-3-7', page: '6-93 و
  /// 6-94')` - so a reader who follows the page lands where the text is.
  final String clause;
  final String page;

  /// Why this build does not do it, in the sheet's words: what the model does
  /// not hold, and not "not implemented".
  final String why;
}

/// The page that says what the app does not design, and what the engineer must.
class ScopePage {
  const ScopePage._();

  /// The items. One today, and the list is the page: a second item is a row
  /// here and nothing else changes.
  static const List<OutOfScopeItem> items = <OutOfScopeItem>[
    OutOfScopeItem(
      element: 'Coupling beams between walls',
      clause: '6-8-3-7',
      page: '6-93, 6-94',
      why: 'The model designs one wall at a time and holds no beam between two '
          'walls, so the coupling beam is designed by hand to this clause: two '
          'crossing sets of diagonal bars, or the section designed to 6-8-3-1 '
          'where the clear span over the thickness is between 2 and 4.',
    ),
  ];

  static pw.Page page({
    required ReportFonts f,
    required String lang,
    required Project project,
    required String member,
    required String revision,
    required DateTime date,
    bool isDemo = false,
    int sheetNumber = 1,
    int sheetCount = 1,
  }) {
    final List<pw.Widget> flow = <pw.Widget>[
      ReportShell.heading(f, lang, docTr(lang, 'Not designed by this app')),
      pw.SizedBox(height: 2),
      for (final OutOfScopeItem item in items) ...<pw.Widget>[
        // The clause sits in the value column and the pages open the note:
        // the value column is 20 mm wide, and a citation that wraps reads as
        // two citations.
        ReportShell.row(
          f,
          lang,
          docTr(lang, item.element),
          item.clause,
          '',
          '${lang == 'ar' ? 'ص' : 'pp'}.${item.page} · ${docTr(lang, item.why)}',
          '',
        ),
        pw.SizedBox(height: 4),
      ],
    ];
    return ReportShell.page(
      f: f,
      lang: lang,
      member: docTr(lang, member),
      subtitle: docTr(
        lang,
        'ECP 203-2025 · the elements this app leaves to the engineer, with the '
        'clause that governs each one',
      ),
      projectName: project.name,
      revision: revision,
      date: date,
      isDemo: isDemo,
      meta: const <(String, String)>[],
      flow: flow,
      showDrawing: false,
      drawing: (double height) => pw.SizedBox.shrink(),
      note: docTr(
        lang,
        'An element on this page is outside the scope of the app, not missing '
        'from this build: the model does not hold what it would take to design '
        'it, and no number for it is printed anywhere in this set. The engineer '
        'designs it to the clause named beside it.',
      ),
      documentTitle: member,
      sheetNumber: sheetNumber,
      sheetCount: sheetCount,
    );
  }
}
