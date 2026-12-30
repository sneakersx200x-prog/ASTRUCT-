// One sheet per element type: the whole family on a page, not a page per member.
//
// The set used to carry a slab sheet, the project's own sheet and the column
// groups - one sheet each - and nothing at all for the beams, the footings, the
// caps, the stair or the ties, although the reading had designed every one of
// them. The engineer's file therefore held the slab and the shop drawings and
// read as a report of half a building.
//
// The element types are one list, [ElementFamily], and the set builds a member
// for every family that is present. A test walks the same list: a family added
// here and given no sheet, or given two pages where a summary is one, fails.
//
// Nothing here computes. Every number is read off the design the reading
// already made, so the sheet and the screen print one run's numbers.
import 'package:pdf/widgets.dart' as pw;

import '../engine/design/column/column_engine.dart';
import '../engine/design/foundation/footing_engine.dart';
import '../engine/design/foundation/tie_beam_engine.dart';
import '../engine/design/loads/beam_loads.dart';
import '../engine/design/model/building_model.dart';
import '../engine/design/slab/slab_panels_for_model.dart';
import '../engine/design/foundation/pile_cap_from_model.dart';
import '../engine/design/stair/stair_detailing.dart';
import '../engine/input/project/project.dart';
import '../engine/results/project_reading.dart';
import 'doc_l10n.dart';
import 'report_fonts.dart';
import 'report_shell.dart';
import 'set_report.dart';

/// The element types a report carries a summary sheet for.
///
/// This enum is the list. A type that is added to [ProjectReading] and not to
/// this list is a type the report silently drops, and the test that walks
/// [ElementFamily.values] is what stops that happening quietly.
enum ElementFamily {
  slab,
  columns,
  beams,
  footings,
  pileCaps,
  stairs,
  tieBeams,
}

/// What one family's sheet says: a heading row and one row per element.
class FamilySheet {
  const FamilySheet({
    required this.title,
    required this.headers,
    required this.rows,
    required this.note,
    this.verdicts = const <String>[],
    this.widths = const <double>[],
  });

  /// The member's name in the index.
  final String title;

  /// The table's heading row, one word per column.
  final List<String> headers;

  /// One row per element: the element's name, then its numbers, one per
  /// column after the first.
  final List<List<String>> rows;

  /// The line under the table: what the sheet is, and what it is not.
  final String note;

  /// One status sentence per row, for the cover's count.
  final List<String> verdicts;

  /// The column widths in points, the element's own column first. Empty means
  /// the builder's default, which fits six narrow columns; a family with a
  /// longer word in a heading says its own, because a heading wider than its
  /// column runs into the one beside it.
  final List<double> widths;
}

/// The family as it stands in one reading: absent when the reading holds no
/// design of it at all, and present - with its refusals - when it does.
extension ElementFamilySheet on ElementFamily {
  /// Whether this reading has anything of this family to print.
  bool presentIn(ProjectReading r) {
    switch (this) {
      case ElementFamily.slab:
        return (r.slabs?.panels.isNotEmpty ?? false) ||
            r.slabPanels.panels.isNotEmpty;
      case ElementFamily.columns:
        return r.columns?.groups.any((ColumnGroupResult g) => g.active) ??
            false;
      case ElementFamily.beams:
        return r.beams.isNotEmpty;
      case ElementFamily.footings:
        return (r.footings?.results.isNotEmpty ?? false) ||
            (r.footings?.skipped.isNotEmpty ?? false);
      case ElementFamily.pileCaps:
        return r.pileCaps?.caps.isNotEmpty ?? false;
      case ElementFamily.stairs:
        return r.stairDetail != null;
      case ElementFamily.tieBeams:
        return r.tieBeams?.runs.isNotEmpty ?? false;
    }
  }

  String titleIn(String lang) => docTr(lang, switch (this) {
    ElementFamily.slab => 'Slab',
    ElementFamily.columns => 'Columns',
    ElementFamily.beams => 'Beams',
    ElementFamily.footings => 'Footings',
    ElementFamily.pileCaps => 'Pile caps',
    ElementFamily.stairs => 'Stair',
    ElementFamily.tieBeams => 'Tie beams',
  });

  /// The sheet, from the reading alone.
  FamilySheet sheetOf(ProjectReading r, Project p, String lang) {
    final String computed = docTr(lang, 'computed');
    switch (this) {
      case ElementFamily.slab:
        final List<SlabPanelRow> panels = <SlabPanelRow>[
          for (final SlabPanel panel
              in (r.slabs?.panels ?? r.slabPanels.panels))
            SlabPanelRow(
              id: panel.id,
              shortM: panel.shortSpanM,
              longM: panel.longSpanM,
              thicknessMm: panel.design.thickness,
            ),
        ];
        return FamilySheet(
          title: titleIn(lang),
          headers: <String>[
            docTr(lang, 'Panel'),
            docTr(lang, 'Short span, m'),
            docTr(lang, 'Long span, m'),
            docTr(lang, 'Thickness, mm'),
            docTr(lang, 'Design'),
          ],
          rows: <List<String>>[
            for (final SlabPanelRow s in panels)
              <String>[
                s.id,
                s.shortM.toStringAsFixed(2),
                s.longM.toStringAsFixed(2),
                s.thicknessMm.toStringAsFixed(0),
                computed,
              ],
          ],
          verdicts: <String>[
            for (final SlabPanelRow _ in panels) 'ARITHMETIC: $computed',
          ],
          note: docTr(
            lang,
            'every panel the project holds, designed on its own numbers; the '
            'sheet for one panel carries the moments, the steel and the checks',
          ),
        );

      case ElementFamily.columns:
        final List<ColumnGroupResult> groups = <ColumnGroupResult>[
          for (final ColumnGroupResult g
              in r.columns?.groups ?? const <ColumnGroupResult>[])
            if (g.active) g,
        ];
        return FamilySheet(
          title: titleIn(lang),
          headers: <String>[
            docTr(lang, 'Group'),
            docTr(lang, 'Section, mm'),
            docTr(lang, 'Bars'),
            docTr(lang, 'Axial, kN'),
            docTr(lang, 'M_dx, kNm'),
            docTr(lang, 'M_dy, kNm'),
            docTr(lang, 'Design'),
          ],
          rows: <List<String>>[
            for (final ColumnGroupResult g in groups)
              <String>[
                g.code,
                '${g.bMm.toStringAsFixed(0)}×${g.hMm.toStringAsFixed(0)}',
                '${g.barCount} Ø${g.barDiaMm.toStringAsFixed(0)}',
                // The group's own axial, not the column's base reaction: the
                // reaction is one number for every group of a column, so two
                // rows of different storeys printed the same demand and the
                // sheet read as two identical columns sized two ways.
                g.puKN.toStringAsFixed(0),
                g.mdXKNm.toStringAsFixed(1),
                g.mdYKNm.toStringAsFixed(1),
                g.settled ? computed : docTr(lang, 'not settled'),
              ],
          ],
          verdicts: <String>[
            for (final ColumnGroupResult g in groups)
              g.settled
                  ? 'ARITHMETIC: $computed'
                  : 'REVIEW: ${docTr(lang, 'the sizing loop stopped while still moving')}',
          ],
          // The moment on this sheet is the column line's envelope, and a
          // reader who compares two bands of one column sees the same number
          // twice and asks why. The sentence is the answer, on the sheet, where
          // the question is asked.
          note: docTr(
            lang,
            'one row per column group the frame gave a moment to; a column the '
            'analysis did not reach is not on this sheet and is named on the '
            'checks page. M_d is the envelope of the column line, not the '
            'the storey the band stands on, so two bands of one column can print one moment',
          ),
        );

      case ElementFamily.beams:
        return FamilySheet(
          title: titleIn(lang),
          headers: <String>[
            docTr(lang, 'Line'),
            docTr(lang, 'Section, mm'),
            docTr(lang, 'A_s bot., mm²'),
            docTr(lang, 'A_s top, mm²'),
            docTr(lang, 'Stirrups, mm'),
            docTr(lang, 'Design'),
          ],
          widths: const <double>[80, 78, 78, 78, 78, 70],
          rows: <List<String>>[
            for (final ({BeamLine line, BeamLineDesign design}) b in r.beams)
              <String>[
                b.line.name,
                '${b.design.design.widthMm.toStringAsFixed(0)}×'
                    '${b.design.design.depthMm.toStringAsFixed(0)}',
                b.design.design.asPosMm2.toStringAsFixed(0),
                b.design.design.asNegMm2.toStringAsFixed(0),
                b.design.design.stirrupSpacingMm.toStringAsFixed(0),
                computed,
              ],
          ],
          verdicts: <String>[
            for (final ({BeamLine line, BeamLineDesign design}) _ in r.beams)
              'ARITHMETIC: $computed',
          ],
          note: docTr(
            lang,
            'one row per beam line the model draws, flexure and shear from the '
            'line its own load was applied to',
          ),
        );

      case ElementFamily.footings:
        final List<FootingResult> results =
            r.footings?.results ?? const <FootingResult>[];
        return FamilySheet(
          title: titleIn(lang),
          headers: <String>[
            docTr(lang, 'Column'),
            docTr(lang, 'Base, m'),
            docTr(lang, 'Depth, mm'),
            docTr(lang, 'Pressure, kPa'),
            docTr(lang, 'A_s B, mm²'),
            docTr(lang, 'A_s L, mm²'),
          ],
          rows: <List<String>>[
            for (final FootingResult f in results)
              <String>[
                f.code,
                '${f.sizeBM.toStringAsFixed(2)}×${f.sizeLM.toStringAsFixed(2)}',
                f.thicknessMm.toStringAsFixed(0),
                f.maxPressure.toStringAsFixed(0),
                f.asB.toStringAsFixed(0),
                f.asL.toStringAsFixed(0),
              ],
            // A column the design refused is a row, not a gap: a footing
            // missing from a table reads as a column with no footing.
            for (final FootingSkipped s
                in r.footings?.skipped ?? const <FootingSkipped>[])
              <String>[s.column, '—', '—', '—', '—', docTr(lang, 'refused')],
          ],
          verdicts: <String>[
            for (final FootingResult _ in results) 'ARITHMETIC: $computed',
            for (final FootingSkipped _
                in r.footings?.skipped ?? const <FootingSkipped>[])
              'REVIEW: ${docTr(lang, 'refused')}',
          ],
          note: docTr(
            lang,
            'one row per column pad, sized on the bearing pressure the soil '
            'report states; a refused pad says so instead of leaving a gap',
          ),
        );

      case ElementFamily.pileCaps:
        final List<PileCapAtColumn> caps =
            r.pileCaps?.caps ?? const <PileCapAtColumn>[];
        return FamilySheet(
          title: titleIn(lang),
          headers: <String>[
            docTr(lang, 'Column'),
            docTr(lang, 'Service, kN'),
            docTr(lang, 'Capacity, kN'),
            docTr(lang, 'Piles'),
            docTr(lang, 'Design'),
          ],
          rows: <List<String>>[
            for (final PileCapAtColumn c in caps)
              <String>[
                c.column,
                c.serviceKN.toStringAsFixed(0),
                c.capacityKN.toStringAsFixed(0),
                '${c.geometry.count}',
                c.result == null ? docTr(lang, 'refused') : computed,
              ],
          ],
          verdicts: <String>[
            for (final PileCapAtColumn c in caps)
              c.result == null
                  ? 'REVIEW: ${docTr(lang, 'refused')}'
                  : 'ARITHMETIC: $computed',
          ],
          note: docTr(
            lang,
            'one row per column on a cap, from the piles the project states',
          ),
        );

      case ElementFamily.stairs:
        final StairDetail? d = r.stairDetail;
        if (d == null) {
          return FamilySheet(
            title: titleIn(lang),
            headers: <String>[docTr(lang, 'Stair')],
            rows: const <List<String>>[],
            note: '',
          );
        }
        return FamilySheet(
          title: titleIn(lang),
          headers: <String>[
            docTr(lang, 'Flights'),
            docTr(lang, 'Waist, mm'),
            docTr(lang, 'Bar, mm'),
            docTr(lang, 'Marks'),
            docTr(lang, 'Mass, kg'),
          ],
          rows: <List<String>>[
            if (d.flights.isEmpty)
              <String>[docTr(lang, 'refused'), '—', '—', '—', '—']
            else
              <String>[
                '${d.flights.length}',
                d.waistMm.toStringAsFixed(0),
                d.barDiaMm.toStringAsFixed(0),
                '${d.marks.length}',
                d.totalMassKg.toStringAsFixed(0),
              ],
          ],
          verdicts: <String>['ARITHMETIC: $computed'],
          note: docTr(
            lang,
            'the stair the plan marks, detailed once; the sheet for it carries '
            'the flights, the bars and the checks',
          ),
        );

      case ElementFamily.tieBeams:
        final List<TieBeamRun> runs = r.tieBeams?.runs ?? const <TieBeamRun>[];
        return FamilySheet(
          title: titleIn(lang),
          headers: <String>[
            docTr(lang, 'Run'),
            docTr(lang, 'From'),
            docTr(lang, 'To'),
            docTr(lang, 'Section, mm'),
            docTr(lang, 'A_s, mm²'),
            docTr(lang, 'Bars'),
          ],
          rows: <List<String>>[
            for (final TieBeamRun t in runs)
              <String>[
                t.id,
                t.fromColumn,
                t.toColumn,
                '${t.widthMm.toStringAsFixed(0)}×${t.depthMm.toStringAsFixed(0)}',
                t.asPerFaceMm2.toStringAsFixed(0),
                '${t.barCount}',
              ],
          ],
          verdicts: <String>[
            for (final TieBeamRun _ in runs) 'ARITHMETIC: $computed',
          ],
          note: docTr(
            lang,
            'the ties between the pads, one row per run, from the same model '
            'the plates draw',
          ),
        );
    }
  }
}

/// A slab panel's four numbers, so the sheet does not reach into the design.
class SlabPanelRow {
  const SlabPanelRow({
    required this.id,
    required this.shortM,
    required this.longM,
    required this.thicknessMm,
  });
  final String id;
  final double shortM;
  final double longM;
  final double thicknessMm;
}

/// The member for one family, or null when the reading holds nothing of it.
SetMember? elementSummaryMember({
  required ElementFamily family,
  required Project project,
  required String lang,
  required ProjectReading reading,
  DateTime? date,
}) {
  if (!family.presentIn(reading)) return null;
  final FamilySheet sheet = family.sheetOf(reading, project, lang);
  if (sheet.rows.isEmpty) return null;
  return SetMember(
    title: sheet.title,
    subtitle: project.name,
    pages: (ReportFonts fonts, int firstPage, int sheetCount) => <pw.Page>[
      summaryPage(
        sheet: sheet,
        project: project,
        lang: lang,
        f: fonts,
        date: date,
        sheetNumber: firstPage,
        sheetCount: sheetCount,
      ),
    ],
  );
}

/// Every summary sheet the project's reading supports, in [ElementFamily]
/// order. The one caller is the set; the page and the test read it too, so
/// what the page promises and what the file carries cannot drift apart.
List<SetMember> elementSummaryMembers({
  required Project project,
  required String lang,
  required ProjectReading reading,
  DateTime? date,
  Set<ElementFamily> except = const <ElementFamily>{},
}) {
  final List<SetMember> out = <SetMember>[];
  for (final ElementFamily family in ElementFamily.values) {
    if (except.contains(family)) continue;
    final SetMember? m = elementSummaryMember(
      family: family,
      project: project,
      lang: lang,
      reading: reading,
      date: date,
    );
    if (m != null) out.add(m);
  }
  return out;
}

/// One page: the family's table, and the line that says what it is.
///
/// One page and no more: a summary that flows to a second page is a member
/// list, which is what this sheet exists instead of. A family too long for the
/// page is a fact the test holds, not something the reader should discover by
/// turning over.
pw.Page summaryPage({
  required FamilySheet sheet,
  required Project project,
  required String lang,
  required ReportFonts f,
  DateTime? date,
  int sheetNumber = 1,
  int sheetCount = 1,
}) {
  final List<double> widths = sheet.widths.isEmpty
      ? <double>[92, ...List<double>.filled(sheet.headers.length - 1, 62)]
      : sheet.widths;

  // A column whose every row says the same word is not information: on a
  // column sheet twenty-four rows reading "computed" is a column of noise
  // where a verdict belongs. It is dropped, and the header with it, so the
  // sheet carries only what differs from row to row.
  // A number that is the same on every row is a fact about the family - every
  // beam detailed at 200 mm - and it stays. A word that is the same on every
  // row is a column of one status, and that is the column that goes.
  bool informative(int c) {
    final Set<String> values = sheet.rows.map((List<String> r) => r[c]).toSet();
    if (values.length > 1) return true;
    final String only = values.first;
    return !RegExp(r'[A-Za-z\u0600-\u06FF]').hasMatch(only);
  }

  final List<int> keep = <int>[
    0,
    for (int c = 1; c < sheet.headers.length; c++)
      if (informative(c)) c,
  ];
  final List<String> headers = <String>[
    for (final int c in keep) sheet.headers[c],
  ];
  final List<List<String>> rows = <List<String>>[
    for (final List<String> row in sheet.rows)
      <String>[for (final int c in keep) row[c]],
  ];
  final List<double> columns = <double>[for (final int c in keep) widths[c]];

  final List<pw.Widget> flow = <pw.Widget>[
    pw.Row(
      children: <pw.Widget>[
        ReportShell.cell(f, lang, headers.first, columns.first, bold: true),
        for (int c = 1; c < headers.length; c++)
          ReportShell.cell(f, lang, headers[c], columns[c], bold: true),
      ],
    ),
    pw.Container(height: 0.6, color: ReportShell.rule),
    for (final List<String> row in rows)
      pw.Row(
        children: <pw.Widget>[
          ReportShell.cell(f, lang, row.first, columns.first),
          for (int c = 1; c < row.length; c++)
            ReportShell.cell(f, lang, row[c], columns[c]),
        ],
      ),
  ];
  return ReportShell.page(
    f: f,
    lang: lang,
    member: sheet.title,
    subtitle: docTr(lang, 'one sheet for the whole family'),
    projectName: project.name,
    revision: 'A',
    date: date ?? DateTime.now(),
    isDemo: false,
    // One fact, and not the project's name: the header block above prints it,
    // and the second copy went through a path that does not shape Arabic, so
    // the name appeared twice and the second time reversed.
    meta: <(String, String)>[(docTr(lang, 'Elements'), '${rows.length}')],
    flow: flow,
    drawing: (double h) => pw.SizedBox.shrink(),
    showDrawing: false,
    note: sheet.note,
    documentTitle: sheet.title,
    sheetNumber: sheetNumber,
    sheetCount: sheetCount,
  );
}
