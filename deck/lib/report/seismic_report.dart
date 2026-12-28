import 'package:pdf/widgets.dart' as pw;

import '../engine/design/seismic/seismic_engine.dart';
import '../engine/input/project/project.dart';
import 'doc_l10n.dart';
import 'report_fonts.dart';
import 'report_shell.dart';

/// The seismic sheet: the two global stability factors, and the clause each is
/// compared against.
///
/// The factors were printed in one row on a card and nowhere else. A number a
/// man signs under is a number on paper: the overturning factor and the sliding
/// factor decide whether the building is held down and whether it slides, and a
/// report that leaves them on a screen leaves them where nobody can check them.
///
/// A factor without its clause is a number with no source. Each one prints with
/// the `SourceRef` the engine carries for it - 8-8-2-4, printed p.151 - and with
/// the composition the clause asks for: overturning against 0.90D + S, sliding
/// against friction.
class SeismicSheet {
  const SeismicSheet._();

  /// The checks this sheet prints, in the order the engineer reads them.
  static const List<String> checkKeys = <String>['overturning', 'sliding'];

  /// The page, from the shell every sheet shares.
  static pw.Page page({
    required ReportFonts f,
    required String lang,
    required Project project,
    required SeismicReport report,
    String member = 'Seismic',
    String revision = 'A',
    DateTime? date,
    bool isDemo = false,
    int sheetNumber = 1,
    int sheetCount = 1,
  }) {
    final List<SeismicCheck> shown = <SeismicCheck>[
      for (final String k in checkKeys)
        ...report.checks.where((SeismicCheck c) => c.key == k),
    ];
    return ReportShell.page(
      f: f,
      lang: lang,
      member: docTr(lang, member),
      // The code's own name over a sheet whose body is already in the reader's language.
      // sheet: deliberately English - a code name and two separators, not prose.
      subtitle: docTr(lang, 'ECP 203-2025 · seismic · global stability'),
      projectName: project.name,
      revision: revision,
      date: date ?? DateTime.now(),
      isDemo: isDemo,
      // The title already says which sheet this is; the strip carries the one
      // fact the body is held to. The label goes in English and the strip
      // translates it - passing it translated printed "الورقة: ورقة".
      meta: <(String, String)>[
        ('Clause', '8-8-2-4 · p.151'),
      ],
      drawing: (double height) => pw.SizedBox(),
      flow: <pw.Widget>[
        ReportShell.section(f, lang, 'Global stability', <pw.Widget>[
          for (final SeismicCheck c in shown)
            ReportShell.row(
              f,
              lang,
              _labelOf(lang, c.key),
              c.value.toStringAsFixed(2),
              '-',
              // The source the check carries, not a clause typed here.
              '${c.source.reference} · p.${c.source.page}',
              c.value >= c.limit ? 'PASS' : 'FAIL',
            ),
        ]),
        pw.SizedBox(height: 6),
        // The sentence the engine wrote for the check, with its own numbers in
        // it: the same words the card shows. The face follows the sentence and
        // not the sheet - the engine writes these in Arabic, and an English
        // sheet that sets them in the Latin face prints a row of empty boxes.
        for (final SeismicCheck c in shown)
          pw.LayoutBuilder(
            builder: (pw.Context ctx, pw.BoxConstraints? b) =>
                ReportShell.paragraph(
              ctx,
              lang,
              // Shaped for the script it is written in, not the sheet's
              // language: the engine writes these sentences in Arabic, and an
              // English sheet that hands them to the writer unshaped prints
              // them backwards.
              ReportShell.say(
                RegExp(r'[\u0600-\u06FF]').hasMatch(c.text) ? 'ar' : lang,
                c.text,
              ),
              pw.TextStyle(
                font: RegExp(r'[\u0600-\u06FF]').hasMatch(c.text)
                    ? f.arabic
                    : f.latin,
                // The engine's sentence carries Latin in it - the clause, the
                // page, the numbers. The Arabic face has no Latin glyphs, so
                // without the fallback those letters print as nothing.
                fontFallback: <pw.Font>[f.latin],
                fontSize: 8,
              ),
              maxWidth: b?.maxWidth ?? ReportShell.pageWidth,
            ),
          ),
      ],
      note: docTr(
        lang,
        'The factors are the engine\'s own: the overturning factor is the resisting moment over the overturning moment under 0.90D + S, and the sliding factor is the friction over the horizontal force. Both are compared with the limit clause 8-8-2-4 states, printed page 151.',
      ),
      documentTitle: docTr(lang, member),
      minDrawingHeight: 0,
      // All table: the two factors and the clause they answer to. An empty
      // DRAWING box under them reads as a drawing that failed to appear.
      showDrawing: false,
      sheetNumber: sheetNumber,
      sheetCount: sheetCount,
    );
  }

  static String _labelOf(String lang, String key) => docTr(
        lang,
        switch (key) {
          'overturning' => 'Overturning factor',
          'sliding' => 'Sliding factor',
          _ => key,
        },
      );
}
