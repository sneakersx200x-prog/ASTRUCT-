// The crossed beams, as the report set prints them.
//
// The module was designed on a screen and printed on nothing: a project could
// carry a two-way panel, an engineer could read every number off the page, and
// the sheet set came out with no mention of it. A module that stops at the
// phone is half a module, and the half it stops at is the one a reviewer holds.
//
// The rows are computed here from the project's own record, through the same
// engine calls the screen makes, so the sheet and the screen cannot tell two
// stories about one panel. The load is the panel's average, computed the way
// the screen computes it, and each row carries the clause it stands on.
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../engine/design/beam/panelled_beams.dart';
import '../engine/input/project/project.dart';
import '../engine/results/check.dart';
import 'doc_l10n.dart';
import 'identity.dart';
import 'report_fonts.dart';
import 'report_shell.dart';

/// The project key the screen writes: `panelled`.
const String kPanelledModule = 'panelled';

/// The panel a project holds, read back as the engine's own design.
///
/// Null when the project has not been designed: a sheet about a panel with no
/// inputs would be a sheet of blanks, and the set says a member is absent
/// rather than printing one.
({
  double longSpanM,
  double shortSpanM,
  PanelledShares shares,
  double averageKnm2,
  String loadBasis,
  ({
    double tsLowMm,
    double tsHighMm,
    double wsKnm2,
    double dShortMm,
    double dLongMm,
    String basis,
    List<String> basisArgs,
  })
  slab,
  PanelledBeamDesign beam,
})
? panelledRecordOf(Project project) {
  final double? longSpan = project.maybeNumber(kPanelledModule, 'longSpan');
  final double? shortSpan = project.maybeNumber(kPanelledModule, 'shortSpan');
  final double? thickness = project.maybeNumber(kPanelledModule, 'thickness');
  final double? width = project.maybeNumber(kPanelledModule, 'width');
  final double? depth = project.maybeNumber(kPanelledModule, 'depth');
  final double? cover = project.maybeNumber(kPanelledModule, 'cover');
  final double? bar = project.maybeNumber(kPanelledModule, 'bar');
  final double? stirrup = project.maybeNumber(kPanelledModule, 'stirrup');
  final double? fcu = project.maybeNumber(kPanelledModule, 'fcu');
  final double? fy = project.maybeNumber(kPanelledModule, 'fy');
  final double? covering = project.maybeNumber(kPanelledModule, 'covering');
  final double? live = project.maybeNumber(kPanelledModule, 'live');
  final double? beamLength = project.maybeNumber(kPanelledModule, 'beamLength');
  if (longSpan == null ||
      shortSpan == null ||
      thickness == null ||
      width == null ||
      depth == null ||
      cover == null ||
      bar == null ||
      fcu == null ||
      fy == null) {
    return null;
  }
  final PanelledShares? shares = panelledShares(
    longSpanM: longSpan,
    shortSpanM: shortSpan,
  );
  if (shares == null) return null;

  final ({
    double slabKnm2,
    double beamKN,
    double areaM2,
    double averageKnm2,
    String basis,
    List<String> basisArgs,
  })?
  average = (covering == null || live == null || beamLength == null)
      ? null
      : panelledAverageLoad(
          shortSpanM: shortSpan,
          longSpanM: longSpan,
          slabThicknessMm: thickness,
          coveringKnm2: covering,
          liveKnm2: live,
          beamWidthMm: width,
          beamDepthMm: depth,
          totalBeamLengthM: beamLength,
        );
  final typed = project.maybeNumber(kPanelledModule, 'w');
  final double? load = typed ?? average?.averageKnm2;
  if (load == null) return null;

  final ({
    double tsLowMm,
    double tsHighMm,
    double wsKnm2,
    double dShortMm,
    double dLongMm,
    String basis,
    List<String> basisArgs,
  })?
  slab = (covering == null || live == null)
      ? null
      : panelledSlabFor(
          shortSpanM: shortSpan,
          slabThicknessMm: thickness,
          coveringKnm2: covering,
          liveKnm2: live,
        );

  // The short-span beam: it takes the larger share and is the one the sheet
  // designs. Which beam a project designed is the screen's choice; the report
  // prints the governing one and says so.
  final PanelledBeamDesign? beam = panelledBeamFor(
    // The aggregate the clear spacing between bars is checked against. It is
    // the mix's number, and a project that has not entered a mix is designed
    // on the 20 mm the common mix uses; the sheet says which.
    nominalMaxAggMm: 20,
    wAverageKnm2: load,
    share: shares.alpha,
    spacingM: longSpan,
    spanM: shortSpan,
    otherSpacingM: longSpan,
    slabThicknessMm: thickness,
    beamWidthMm: width,
    beamDepthMm: depth,
    coverMm: cover,
    barMm: bar,
    fcu: fcu,
    fy: fy,
    stirrupMm: stirrup ?? 8,
  );
  if (beam == null || beam.refused || slab == null || average == null) {
    return null;
  }
  return (
    longSpanM: longSpan,
    shortSpanM: shortSpan,
    shares: shares,
    averageKnm2: average.averageKnm2,
    loadBasis: average.basis,
    slab: slab,
    beam: beam,
  );
}

/// The panel's rows, label and value, in the report's language.
///
/// Each value carries its clause on the same line: the sheet is read away from
/// the app, and a number with no page beside it is a number the reviewer has to
/// take on trust.
List<(String, String)> panelledReportRows(Project project, String lang) {
  final record = panelledRecordOf(project);
  if (record == null) return const <(String, String)>[];
  final PanelledBeamDesign beam = record.beam;
  final slab = record.slab;
  final String thickness = project
      .maybeNumber(kPanelledModule, 'thickness')!
      .toStringAsFixed(0);

  String verdict(bool ok, String pass, String review) =>
      ok ? docTr(lang, pass) : docTr(lang, review);

  final bool thicknessInRange =
      double.parse(thickness) >= slab.tsLowMm &&
      double.parse(thickness) <= slab.tsHighMm;
  final bool thicknessOverFloor = double.parse(thickness) >= panelledSlabFloorMm;
  final bool legsCover = beam.legsCheck.verdict == CheckVerdict.pass;

  return <(String, String)>[
    (
      docTr(lang, 'The panel'),
      '${record.shortSpanM.toStringAsFixed(2)} × '
          '${record.longSpanM.toStringAsFixed(2)} m · '
          '${docTr(lang, 'the share of the short-span beam')} '
          '${record.shares.alpha.toStringAsFixed(3)} · 6-2-4 p.6-16',
    ),
    (
      docTr(lang, 'The average load'),
      '${record.averageKnm2.toStringAsFixed(2)} kN/m2 · '
          '${docTr(lang, 'the slab, the beams and the build-up')} · '
          'Eq (3-1) p.3-2',
    ),
    (
      docTr(lang, 'The slab thickness'),
      '$thickness mm · ${slab.tsLowMm.toStringAsFixed(0)}–'
          '${slab.tsHighMm.toStringAsFixed(0)} mm · '
          '${verdict(thicknessInRange, 'inside the ratio', 'outside the ratio')} '
          '· 4-3-1-3-2 p.4-66',
    ),
    (
      docTr(lang, 'The slab floor of 100 mm'),
      '$thickness / ${panelledSlabFloorMm.toStringAsFixed(0)} mm · '
          '${verdict(thicknessOverFloor, 'passed', 'failed')} · 4-3-1-3-2 p.4-66',
    ),
    (
      docTr(lang, 'The slab depth'),
      '${slab.dShortMm.toStringAsFixed(0)} mm ${docTr(lang, 'short direction')} · '
          '${slab.dLongMm.toStringAsFixed(0)} mm ${docTr(lang, 'long direction')} · '
          'table (4-13) p.4-72',
    ),
    (
      docTr(lang, 'The slab steel, each way'),
      '${panelledSlabSteelMm2PerM.toStringAsFixed(0)} mm2/m · '
          '${docTr(lang, 'lecture 2 slide 19, practice')} · '
          '${docTr(lang, '6-2-1-2-3 pp.6-6 to 6-7')}',
    ),
    (
      docTr(lang, 'The line load on the beam'),
      '${beam.lineLoadKNm.toStringAsFixed(2)} kN/m · 6-2-4 p.6-16',
    ),
    (
      docTr(lang, 'The design moment'),
      '${beam.designMomentKNm.toStringAsFixed(2)} kN.m · '
          '${docTr(lang, 'after the skew reduction')} '
          '${beam.reduction.toStringAsFixed(3)} · 4-2-1-2-4 p.4-10',
    ),
    (
      docTr(lang, 'The effective depth'),
      '${beam.effectiveDepthMm.toStringAsFixed(0)} mm · '
          '${beam.layers > 1 ? docTr(lang, 'two layers or more') : docTr(lang, 'one layer')} · '
          'table (4-13) p.4-72',
    ),
    (
      docTr(lang, 'The steel'),
      '${beam.asMm2.toStringAsFixed(0)} mm2 · ${beam.bars} · 4-2-1-2-4 p.4-10',
    ),
    (
      docTr(lang, 'The shear'),
      '${beam.shearKN.toStringAsFixed(1)} kN · '
          '${beam.stirrupSpacingMm.isFinite ? '${beam.stirrupSpacingMm.toStringAsFixed(0)} mm' : '—'} '
          '· 4-2-2-1-6 p.4-21',
    ),
    (
      docTr(lang, 'The bars on the legs'),
      '${beam.legsCheck.value?.toStringAsFixed(0) ?? '—'} / '
          '${beam.legsCheck.limit?.toStringAsFixed(0) ?? '—'} · '
          '${verdict(legsCover, 'a bar on every leg', 'a detailing decision')} · '
          '4-2-2-1-6-b',
    ),
    (
      docTr(lang, 'The load factors'),
      docTr(
        lang,
        'Eq (3-1) 1.40 dead and 1.60 live; Eq (3-2) 1.50 of both under it',
      ),
    ),
  ];
}

/// The panel's page in the report set.
///
/// One sheet: the inputs, the slab, the beam, and the verdict on each line, the
/// same shape the other members print.
class PanelledReport {
  const PanelledReport._();

  /// The sheet as a PDF of its own, so a panel can be printed without the set.
  static Future<List<int>> pdf({
    required Project project,
    required String lang,
    DateTime? date,
    bool isDemo = false,
  }) async {
    final ReportFonts f = await ReportFonts.load();
    final pw.Document doc = pw.Document(
      theme: f.theme(),
      title: '${docTr(lang, 'Crossed beams')} — ${project.name}',
      author: kAppName,
      creator: kAppName,
      producer: kAppName,
    );
    doc.addPage(
      page(f: f, lang: lang, project: project, date: date),
    );
    return doc.save();
  }

  static pw.Page page({
    required Project project,
    required String lang,
    required ReportFonts f,
    DateTime? date,
    int sheetNumber = 1,
    int sheetCount = 1,
  }) {
    final List<(String, String)> rows = panelledReportRows(project, lang);
    return ReportShell.page(
      f: f,
      lang: lang,
      member: docTr(lang, 'Crossed beams'),
      subtitle: docTr(
        lang,
        'ECP 203-2025 · a two-way panel on a grid of beams · 6-2-4 p.6-16',
      ),
      projectName: project.name,
      revision: 'A',
      date: date ?? DateTime.now(),
      isDemo: false,
      meta: <(String, String)>[for (final r in rows.take(4)) (r.$1, r.$2)],
      flow: <pw.Widget>[
        ReportShell.section(f, lang, docTr(lang, 'Crossed beams'), <pw.Widget>[
          for (final r in rows)
            pw.Row(
              children: <pw.Widget>[
                ReportShell.cell(f, lang, r.$1, 74),
                ReportShell.cell(f, lang, r.$2, 168, runs: true),
              ],
            ),
        ]),
      ],
      drawing: (double h) => pw.SizedBox.shrink(),
      showDrawing: false,
      note: docTr(
        lang,
        'the share each beam takes is the practice of the two-way panel; the '
        'clause sends a crossing grid to an elastic analysis and prints no '
        'coefficients',
      ),
      documentTitle: docTr(lang, 'Crossed beams'),
      sheetNumber: sheetNumber,
      sheetCount: sheetCount,
    );
  }
}
