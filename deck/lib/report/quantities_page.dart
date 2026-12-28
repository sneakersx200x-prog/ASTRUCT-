import 'package:pdf/widgets.dart' as pw;

import '../engine/design/model/building_model.dart';
import '../engine/design/quantities/material_takeoff.dart';
import '../engine/design/quantities/project_materials.dart';
import '../engine/design/quantities/quantity_board.dart';
import '../engine/input/project/project.dart';
import '../engine/results/check.dart';
import '../engine/results/checks_for_model.dart';
import '../engine/results/project_reading.dart';
import 'doc_l10n.dart';
import 'report_fonts.dart';
import 'report_shell.dart';

/// One figure the quantities page prints, with what it was divided by.
class QuantityFigure {
  const QuantityFigure({
    required this.label,
    required this.value,
    required this.unit,
    this.perM2,
  });

  /// A key in the dictionary, so an Arabic set prints an Arabic label.
  final String label;
  final String value;
  final String unit;

  /// The same quantity over the plan area, which is the number an engineer
  /// compares one building with another by.
  final String? perM2;
}

/// One use the cement went to, and its share of the total.
class CementUse {
  const CementUse({required this.label, required this.tonnes, required this.share});

  final String label;
  final double tonnes;

  /// 0 to 1. Zero when the total is zero, which is a set with no cement rather
  /// than four uses of nothing.
  final double share;
}

/// The quantities and the checks, on paper.
///
/// He pointed at the page in the old app's report and said it was weak and must
/// not be deleted. The tree it was deleted from had no report layer at all; this
/// is the page rebuilt where the report now lives, and built from the one
/// reading of the project that the results screen reads ([ProjectReading]), so
/// the sheet and the screen cannot print two bills for one building.
///
/// Nothing here invents a number. A chain that did not answer prints the reason
/// it did not, and a check an engine does not make is counted as not made rather
/// than shown as a pass.
class QuantityPage {
  const QuantityPage._();

  /// The figures an engineer reads first: how much concrete, how much steel, and
  /// both over the plan area.
  static List<QuantityFigure> figures(
    ProjectReading reading,
    BuildingModel model,
  ) {
    final QuantityBoard? board = reading.board;
    final double area = model.planAreaM2;
    if (board == null) return const <QuantityFigure>[];
    String per(double v) =>
        area <= 0 ? '' : (v / area).toStringAsFixed(3);
    return <QuantityFigure>[
      QuantityFigure(
        label: 'Concrete',
        value: board.concreteM3.toStringAsFixed(1),
        unit: 'm³',
        perM2: per(board.concreteM3),
      ),
      QuantityFigure(
        label: 'Reinforcement',
        value: board.steelTonnes.toStringAsFixed(2),
        unit: 't',
        perM2: per(board.steelKg),
      ),
      QuantityFigure(
        label: 'Formwork',
        value: board.formworkM2.toStringAsFixed(1),
        unit: 'm²',
        perM2: per(board.formworkM2),
      ),
      QuantityFigure(
        label: 'Excavation',
        value: board.excavationM3.toStringAsFixed(1),
        unit: 'm³',
        perM2: per(board.excavationM3),
      ),
    ];
  }

  /// The cement, split by what it was used for: the donut in his old report,
  /// as rows with the share each one takes.
  static List<CementUse> cement(ProjectMaterials? materials) {
    final MaterialTakeoff? t = materials?.takeoff;
    if (t == null) return const <CementUse>[];
    final double total = t.cementTotalT;
    double share(double v) => total <= 0 ? 0 : v / total;
    return <CementUse>[
      CementUse(label: 'Concrete', tonnes: t.cementConcreteT, share: share(t.cementConcreteT)),
      CementUse(label: 'Plaster', tonnes: t.cementPlasterT, share: share(t.cementPlasterT)),
      CementUse(label: 'Masonry', tonnes: t.cementMasonryT, share: share(t.cementMasonryT)),
      CementUse(label: 'Floors', tonnes: t.cementFloorT, share: share(t.cementFloorT)),
    ];
  }

  /// How many checks came out each way. The tally is the page's first sentence
  /// about the design: a sheet that printed only the failures would read as a
  /// building where nothing else was checked.
  static Map<CheckVerdict, int> tally(List<ElementCheck> checks) {
    final Map<CheckVerdict, int> out = <CheckVerdict, int>{};
    for (final ElementCheck c in checks) {
      out[c.check.verdict] = (out[c.check.verdict] ?? 0) + 1;
    }
    return out;
  }

  /// The checks that failed or were not computed, one row per kind of check
  /// with how many elements it hit.
  ///
  /// A row per element was the first version of this page, and it printed the
  /// same two sentences eighteen times: a page that repeats itself buries the
  /// fact the reader needs - which checks the design has not got - under a list
  /// he stops reading at the third line.
  static List<({String name, String source, CheckVerdict verdict, int count})>
      gaps(List<ElementCheck> checks) {
    final Map<String, ({String name, String source, CheckVerdict verdict, int count})>
        byKey = <String, ({String name, String source, CheckVerdict verdict, int count})>{};
    for (final ElementCheck c in checks) {
      final CheckVerdict v = c.check.verdict;
      if (v != CheckVerdict.fail && v != CheckVerdict.notComputed) continue;
      final String source = c.check.source.page.isEmpty
          ? c.check.source.reference
          : '${c.check.source.reference} · ${c.check.source.page}';
      final String key = '${v.name}|${c.check.nameKey}|$source';
      final ({String name, String source, CheckVerdict verdict, int count})? existing =
          byKey[key];
      byKey[key] = (
        name: c.check.nameKey,
        source: source,
        verdict: v,
        count: (existing?.count ?? 0) + 1,
      );
    }
    final List<({String name, String source, CheckVerdict verdict, int count})> out =
        byKey.values.toList()
          ..sort((a, b) {
            final int byVerdict = a.verdict.index.compareTo(b.verdict.index);
            return byVerdict != 0 ? byVerdict : b.count.compareTo(a.count);
          });
    return out;
  }

  /// The bill by part: one row per part of the concrete, steel, formwork and
  /// earthwork, with the amount it carries or the reason it carries none.
  ///
  /// The parts are the board's own, so the table is the bill and not a second
  /// summary of it: a part the engine could not count prints its missing input
  /// in the place its number would be.
  static List<({String label, String value, String unit, String missing})> bill(
      ProjectReading reading) {
    final QuantityBoard? board = reading.board;
    if (board == null) {
      return const <({String label, String value, String unit, String missing})>[];
    }
    final List<({String label, String value, String unit, String missing})> out =
        <({String label, String value, String unit, String missing})>[];
    for (final QuantitySection section in board.sections) {
      for (final QuantityLine line in section.lines) {
        if (line.isTotal) continue;
        out.add((
          label: line.label,
          value: line.amount == null ? '' : line.amount!.toStringAsFixed(1),
          unit: line.unit,
          missing: line.missing ?? '',
        ));
      }
    }
    return out;
  }

  static pw.Page page({
    required ReportFonts f,
    required String lang,
    required Project project,
    required ProjectReading reading,
    required BuildingModel model,
    required String member,
    required String revision,
    required DateTime date,
    bool isDemo = false,
    int sheetNumber = 1,
    int sheetCount = 1,
  }) {
    final List<QuantityFigure> figs = figures(reading, model);
    final List<CementUse> uses = cement(reading.materials);
    final List<ElementCheck> checks = checksForModel(reading);
    final Map<CheckVerdict, int> counts = tally(checks);
    final List<({String name, String source, CheckVerdict verdict, int count})>
        named = gaps(checks);

    final List<pw.Widget> flow = <pw.Widget>[
      ReportShell.heading(f, lang, docTr(lang, 'The quantities')),
      pw.SizedBox(height: 2),
      for (final QuantityFigure q in figs)
        ReportShell.row(
          f,
          lang,
          docTr(lang, q.label),
          q.value,
          q.unit,
          '',
          '',
          latinAfter: q.perM2 == null || q.perM2!.isEmpty
              ? ''
              : '· ${q.perM2} ${docTr(lang, q.unit == 't' ? 'kg' : q.unit)}/m²',
        ),
      if (uses.isNotEmpty) ...<pw.Widget>[
        pw.SizedBox(height: 6),
        ReportShell.heading(f, lang, docTr(lang, 'The cement, by use')),
        pw.SizedBox(height: 2),
        for (final CementUse u in uses)
          ReportShell.row(
            f,
            lang,
            docTr(lang, u.label),
            u.tonnes.toStringAsFixed(1),
            't',
            '',
            '',
            latinAfter: '· ${(u.share * 100).toStringAsFixed(0)}%',
          ),
      ] else if (reading.materials != null) ...<pw.Widget>[
        // The section stays when it has no numbers, and says what it is waiting
        // for. A block that vanishes reads as a page that never carried it, and
        // the reader cannot tell "this building uses no cement" from "nobody
        // entered the wall thickness" - the two are different answers and only
        // one of them is his to fix.
        pw.SizedBox(height: 6),
        ReportShell.heading(f, lang, docTr(lang, 'The cement, by use')),
        pw.SizedBox(height: 2),
        // One row, not one per input: the list is long and the sheet has one
        // page. It is the whole list, so the reader can enter all of it in one
        // sitting instead of coming back for the next missing key.
        ReportShell.row(
          f,
          lang,
          docTr(lang, 'Not computed'),
          '',
          '',
          reading.materials!.missing.join(' · '),
          'NOT ENTERED',
        ),
      ],
      if (bill(reading).isNotEmpty) ...<pw.Widget>[
        pw.SizedBox(height: 6),
        ReportShell.heading(f, lang, docTr(lang, 'The bill, part by part')),
        pw.SizedBox(height: 2),
        for (final ({String label, String value, String unit, String missing}) b
          in bill(reading).take(18))
          ReportShell.row(
            f,
            lang,
            docTr(lang, b.label),
            b.value,
            b.unit,
            b.missing,
            '',
          ),
      ],
      pw.SizedBox(height: 6),
      ReportShell.heading(f, lang, docTr(lang, 'The design checks')),
      pw.SizedBox(height: 2),
      for (final MapEntry<CheckVerdict, int> e in counts.entries)
        ReportShell.row(
          f,
          lang,
          // The verdict in words, not its glyph: the report's fonts have no
          // check mark, and a mark that draws as nothing is a column that says
          // nothing while looking like it said something.
          docTr(lang, e.key.en),
          '${e.value}',
          '',
          '',
          '',
        ),
      for (final ({String name, String source, CheckVerdict verdict, int count}) c
          in named.take(16))
        ReportShell.row(
          f,
          lang,
          docTr(lang, c.name),
          '${c.count}',
          '',
          c.source,
          docTr(lang, c.verdict.en),
        ),
    ];

    return ReportShell.page(
      f: f,
      lang: lang,
      member: docTr(lang, member),
      subtitle: docTr(
        lang,
        'ECP 203-2025 · the bill and the checks, from one reading of the '
        'project',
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
        'Every figure on this page comes from one run of the design chain, the '
        'same run the results screen reads. A check whose engine does not make '
        'it yet is counted as not made, not as a pass.',
      ),
      documentTitle: member,
      sheetNumber: sheetNumber,
      sheetCount: sheetCount,
    );
  }
}
