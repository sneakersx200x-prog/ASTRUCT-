// The ribbed panel on paper: the panel the building holds, its ribs, its
// topping, its transverse ribs and its steel, with where each number came from.
//
// The report set used to print a sheet titled "Solid slab panel" for a building
// whose slabs are ribbed: the one-way panel engine designed a slab that is not
// in the building, and the sheet said so in the only place nobody reads - its
// own title. This is the ribbed panel's sheet, built from the same design the
// screen shows and the schedule counts.
import '../engine/design/schedule/bar_schedules.dart' show ribbedPanelSteelKg;
import '../engine/design/slab/ribbed_slab.dart';
import '../engine/design/slab/slab_ribbed_for_model.dart';
import '../engine/input/project/project.dart';
import 'package:pdf/widgets.dart' as pw;

import 'doc_l10n.dart';
import 'report_doc.dart';
import 'report_fonts.dart';
import 'report_shell.dart';

class RibbedSlabReport {
  RibbedSlabReport({
    required this.lang,
    required this.project,
    required this.panel,
    this.member,
    this.revision = 'A',
    this.isDemo = false,
    this.date,
    this.sheetNumber = 1,
    this.sheetCount = 1,
  });

  final String lang;
  final Project project;
  final RibbedPanel panel;
  final String? member;
  final String revision;
  final bool isDemo;
  final DateTime? date;

  /// The sheet's place in the set, printed in its title block. The set numbers
  /// its drawing sheets; a sheet that prints "1 of 1" beside a cover that counts
  /// two is the same file saying two different things.
  final int sheetNumber;
  final int sheetCount;

  String get projectName => project.name;

  RibbedInputs get i => panel.inputs;
  RibbedPanelDesign get d => panel.design;

  static String _f(double v) => v.toStringAsFixed(0);
  static String _f2(double v) => v.toStringAsFixed(2);

  ReportRow _row(String label, String value, String unit, String source,
          [String tag = '']) =>
      ReportRow(
        label: docTr(lang, label),
        value: value,
        unit: unit,
        source: docTr(lang, source),
        // The tag is a word a reader sees - "متحقق من الكود" - so it goes
        // through the same dictionary the label and the source do.
        tag: tag.isEmpty ? '' : docTr(lang, tag),
      );

  /// The verdict: a limit the panel does not meet, or a number the app does not
  /// claim. Nothing else turns it, because nothing else is a question.
  String get verdictWord => d.limitFailures.isEmpty ? 'SAFE' : 'REVIEW';

  String get verdictNote {
    if (d.limitFailures.isEmpty) {
      return docTr(lang, 'The panel meets the dimensional limits the app holds.');
    }
    return docTr(lang, 'The panel does not meet these limits: ') +
        d.limitFailures
            .map((RibLimitFailure f) =>
                '${f.clause} · ${f.what} (${_f(f.given)} / ${f.required} ${f.unit})')
            .join(' · ');
  }

  List<ReportSection> get sections {
    final RibSteel? rib = d.rib;
    final ToppingSteel? top = d.topping;
    final RibCurtailment? cur = d.curtailment;
    final TransverseRib? trv = d.transverse;
    final ToppingMesh longMesh = toppingMeshFor(
      areaPerM: top?.distributionMeshMm2PerM ?? 0,
      toppingBarMm: i.toppingBarMm,
    );
    final ToppingMesh shortMesh = toppingMeshFor(
      areaPerM: top == null
          ? 0
          : (top.asFlexureMm2PerM > top.asMinMm2PerM
              ? top.asFlexureMm2PerM
              : top.asMinMm2PerM),
      toppingBarMm: i.toppingBarMm,
    );
    return <ReportSection>[
      ReportSection(docTr(lang, 'Geometry'), <ReportRow>[
        _row('Panel', panel.id, '', 'the building\'s own panel'),
        _row('Short span', _f2(i.shortSpanM), 'm', 'the grid'),
        _row('Long span', _f2(i.longSpanM), 'm', 'the grid'),
        _row(i.kind == RibbedKind.waffle ? 'Rib spacing S, centres' : 'Clear space between ribs e',
            _f(i.spacingMm), 'mm', 'inputs'),
        _row('Rib width b', _f(i.ribWidthMm), 'mm', 'inputs'),
        _row('Topping ts', _f(i.toppingMm), 'mm', 'inputs'),
        _row('Overall depth t', _f(i.depthMm), 'mm', 'inputs'),
      ]),
      ReportSection(docTr(lang, 'Materials'), <ReportRow>[
        _row('Concrete fcu', _f(i.fcu), 'MPa', 'inputs', 'CODE-VERIFIED'),
        _row('Steel fy', _f(i.fy), 'MPa', 'inputs', 'CODE-VERIFIED'),
        _row('Cover', _f(i.coverMm), 'mm', 'inputs'),
        _row('Rib bar', _f(i.barMm), 'mm', 'inputs'),
        _row('Topping bar',
            i.toppingBarMm == null ? '—' : _f(i.toppingBarMm!), 'mm', 'inputs'),
      ]),
      if (rib != null)
        ReportSection(docTr(lang, 'Rib'), <ReportRow>[
          _row('Moment per rib', _f2(rib.momentPerRibKNm), 'kN.m', 'w l^2/8 on the rib'),
          _row('Effective depth', _f(rib.effectiveDepthMm), 'mm', 'inputs'),
          _row('As required', _f(rib.asRequiredMm2), 'mm2', 'the app\'s own flexure formula'),
          _row('As minimum', _f(rib.asMinMm2), 'mm2', 'cl. 6-2-1-2-3 on b·t',
              'CODE-VERIFIED'),
          _row('Governed by', rib.governedByMinimum ? 'minimum' : 'flexure', '',
              rib.governedByMinimum ? 'the minimum governs' : 'the moment governs'),
        ]),
      if (top != null)
        ReportSection(docTr(lang, 'Topping'), <ReportRow>[
          _row('As flexure', _f(top.asFlexureMm2PerM), 'mm2/m',
              'the app\'s own formula on a one-metre strip'),
          _row('As minimum', _f(top.asMinMm2PerM), 'mm2/m',
              'cl. 6-2-1-2-3 on the topping section', 'CODE-VERIFIED'),
          _row('Distribution mesh', _f(top.distributionMeshMm2PerM), 'mm2/m',
              'cl. 6-2-2-2 · p. 6-14: 3 Ø6 per metre', 'CODE-VERIFIED'),
          _row('Mesh long way',
              longMesh.counted
                  ? 'Ø${_f(longMesh.barMm!)} @ ${_f(longMesh.spacingMm!)}'
                  : '—',
              'mm',
              longMesh.counted
                  ? 'cl. 6-2-1-3-4-أ · p. 6-9 caps the spacing at 200 mm - the two-way slab clause, applied to this topping'
                  : (longMesh.refusal ?? ''),
              longMesh.counted ? 'CODE-VERIFIED' : 'REVIEW'),
          _row('Mesh short way',
              shortMesh.counted ? 'Ø${_f(shortMesh.barMm!)} @ ${_f(shortMesh.spacingMm!)}' : '—',
              'mm',
              shortMesh.counted
                  ? 'cl. 6-2-1-3-4-أ · p. 6-9 caps the spacing at 200 mm - the two-way slab clause, applied to this topping'
                  : (shortMesh.refusal ?? ''),
              shortMesh.counted ? 'CODE-VERIFIED' : 'REVIEW'),
        ]),
      if (cur != null)
        ReportSection(docTr(lang, 'Rib bars'), <ReportRow>[
          _row('Bars per rib', '${cur.barsRequired}', '', 'arithmetic on the area'),
          _row('Running to the support', '${cur.barsToSupport}', '',
              'two bars run to the support, this app\'s own floor'),
          _row('May stop at',
              cur.cutOffFromFaceMm == null ? '—' : _f(cur.cutOffFromFaceMm!),
              cur.cutOffFromFaceMm == null ? '' : 'mm',
              cur.cutOffFromFaceMm == null
                  ? 'the print sets no moment along the span, so this app claims no cut-off point: every bar runs to the support'
                  : 'where the moment passes what the running bars carry, plus Ld',
              cur.cutOffFromFaceMm == null ? 'REVIEW' : ''),
          _row('Development length', _f(cur.developmentMm), 'mm',
              'cl. 4-2-5-4-1', 'CODE-VERIFIED'),
        ]),
      if (trv != null)
        ReportSection(docTr(lang, 'Transverse ribs'), <ReportRow>[
          _row('Count', '${trv.count}', 'rib', 'cl. 6-2-2-2 · pp. 6-14, 6-15',
              'CODE-VERIFIED'),
          _row('Bottom steel', _f(trv.bottomSteelMm2), 'mm2',
              'copied from the main rib: the app\'s own decision'),
          _row('Top steel', _f(trv.topSteelMm2), 'mm2',
              'copied from the main rib: the app\'s own decision'),
        ]),
      ReportSection(docTr(lang, 'Panel steel'), <ReportRow>[
        _row('Total', ribbedPanelSteelKg(panel).toStringAsFixed(1), 'kg',
            'the sum of the panel\'s own schedule rows'),
      ]),
    ];
  }

  pw.Page page(ReportFonts f) {
    final flow = <pw.Widget>[
      for (final ReportSection s in sections) ...<pw.Widget>[
        ReportShell.heading(f, lang, s.heading),
        pw.SizedBox(height: 2),
        for (final ReportRow r in s.rows)
          ReportShell.row(f, lang, r.label, r.value, r.unit, r.source, r.tag),
        pw.SizedBox(height: 8),
      ],
    ];
    return ReportShell.page(
      f: f,
      lang: lang,
      member: docTr(lang, member ?? 'Ribbed slab panel'),
      subtitle: docTrf(
        lang,
        'ECP 203-2025 · one-way ribbed slab · {0} × {1} m · t {2} mm, fcu {3}, fy {4}',
        <String>[
          _f2(i.shortSpanM),
          _f2(i.longSpanM),
          _f(i.depthMm),
          _f(i.fcu),
          _f(i.fy),
        ],
      ),
      projectName: projectName,
      revision: revision,
      date: date ?? DateTime.now(),
      isDemo: isDemo,
      meta: <(String, String)>[
        (docTr(lang, 'Panel'), panel.id),
        (docTr(lang, 'Ribs at'), '${_f(i.spacingMm)} mm'),
      ],
      flow: flow,
      // The sheet's drawing is not on paper yet: the section is drawn on the
      // screen from the same numbers, and a plate is the next step. A blank
      // space under a title that promises a section would be worse than a sheet
      // that says what it holds.
      drawing: (double height) => pw.SizedBox(height: height),
      showDrawing: false,
      sheetNumber: sheetNumber,
      sheetCount: sheetCount,
      note: docTr(lang, 'The section is drawn on the screen from the same '
          'numbers; the plate is a separate file.'),
      documentTitle: docTr(lang, 'Ribbed slab panel'),
    );
  }
}
