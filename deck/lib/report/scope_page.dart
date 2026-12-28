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
      why: 'The app designs one wall at a time and holds no beam between two '
          'walls, so it does not design the coupling beam. It checks the clause '
          'as far as the beam\'s own numbers go, on the wall page: the route the '
          'clear span over the thickness sends it down, the four bars in each '
          'diagonal set, and q_u of Eq 6-66. It chooses no section and no steel.',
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
      ReportShell.heading(f, lang, docTr(lang, 'What this app does not design')),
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
          '${docTr(lang, 'pp.')}${item.page} · ${docTr(lang, item.why)}',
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
        'Nothing on this page is designed by this build, and each row says what '
        'the app does check: a number it could not compute is not printed '
        'anywhere in this set, and the element itself is the engineer\'s, to the '
        'clause named beside it. The drawings leave the app as the whole set the '
        'register holds, one file per plate, and a plate the set cannot draw is '
        'named in the export rather than left out of it.',
      ),
      documentTitle: member,
      sheetNumber: sheetNumber,
      sheetCount: sheetCount,
    );
  }
}
