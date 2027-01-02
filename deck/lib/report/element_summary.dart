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

import '../data/models.dart' show fmtNum;
import '../engine/design/column/column_engine.dart';
import '../engine/design/foundation/footing_engine.dart';
import '../engine/design/foundation/tie_beam_engine.dart';
import '../engine/design/loads/beam_loads.dart';
import '../engine/design/model/building_model.dart';
import '../engine/design/quantities/family_quantities.dart';
import '../engine/design/slab/slab_panels_for_model.dart';
import '../engine/design/foundation/pile_cap_from_model.dart';
import '../engine/design/stair/stair_detailing.dart';
import '../engine/input/project/project.dart';
import '../engine/results/project_reading.dart';
import 'doc_l10n.dart';
import '../engine/design/walls/wall_engine.dart';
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
  walls,
}

/// What one family's sheet says: a heading row and one row per element.
class FamilySheet {
  const FamilySheet({
    required this.title,
    required this.headers,
    required this.rows,
    required this.note,
    this.keys = const <String?>[],
    this.quantities,
    this.verdicts = const <String>[],
    this.widths = const <double>[],
    this.refusal,
    this.preamble,
    this.reasons = const <String>[],
  });

  /// The member's name in the index.
  final String title;

  /// The table's heading row, one word per column.
  final List<String> headers;

  /// One row per element: the element's name, then its numbers, one per
  /// column after the first.
  final List<List<String>> rows;

  /// The bill's key for each row, in the same order as [rows]: the member whose
  /// concrete and steel the sheet prints beside the design's own numbers. Null
  /// on a row that is not a member - a refused panel, a skipped pad - which
  /// prints the "not measured" word in both quantity columns.
  final List<String?> keys;

  /// The family's concrete and steel: the bill's lines for the family, and the
  /// figures it holds member by member. The two columns and the total row come
  /// from here, so a sheet cannot print a total the bill does not have.
  final FamilyQuantities? quantities;

  /// The line under the table: what the sheet is, and what it is not.
  final String note;

  /// One status sentence per row, for the cover's count.
  final List<String> verdicts;

  /// A sentence the engine wrote about the family as a whole, printed above
  /// the table: the reason it could not wire something the design needed.
  ///
  /// Not a refusal - the pads below it are designed. It is the lateral cases
  /// failing to reach their columns, which the footings screen prints and the
  /// report did not, so a pad whose horizontal load was never taken printed as
  /// an ordinary row.
  final String? preamble;

  /// One line per element the engine refused, in the engine's own words: the
  /// element's name and why it has no design. A refused element that prints
  /// "refused" and nothing else is a page that decided something and will not
  /// say what.
  final List<String> reasons;

  /// Why there is no design to tabulate, when the family was refused.
  ///
  /// A family that refused is a sheet, not a gap: a stair the space refused has
  /// no flights, and a sheet that printed four dashes under "Flights" told the
  /// reader the design had decided something and would not say what. The cause
  /// is on the page in the engine's own sentence.
  final String? refusal;

  /// Every row must carry exactly one cell per heading, and one verdict per row.
  ///
  /// The stair sheet printed a heading row over cells that had no name column:
  /// the flight count was read as the stair's name and the weight as a bar
  /// count, and every cell under it was read as the heading to its left. A
  /// table whose rows and headings disagree does not look broken, it lies
  /// quietly - so the sheet refuses to print, and the guard is here once rather
  /// than repeated in seven writers.
  void verifyShape() {
    for (int i = 0; i < rows.length; i++) {
      if (rows[i].length != headers.length) {
        throw StateError(
          'the $title sheet has ${headers.length} headings and row $i has '
          '${rows[i].length} cells: a cell with no heading of its own is read '
          // sheet: deliberately English - a guard's own message to the developer,
          // never printed on a sheet: the page cannot reach this throw.
          'as the heading to its left',
        );
      }
    }
    if (verdicts.isNotEmpty && verdicts.length != rows.length) {
      throw StateError(
        'the $title sheet has ${rows.length} rows and ${verdicts.length} '
        // sheet: deliberately English - a guard's own message, never printed.
        'verdicts: the cover counts the rows by the verdicts',
      );
    }
    // A row with no key is a row whose concrete and steel columns print the
    // "not measured" word, and a row that lost its key while the family kept
    // its quantity map is a column of dashes over a total that has the numbers
    // in it. The two lists are one list written twice, so they are compared
    // once, here.
    if (rows.isNotEmpty && keys.isNotEmpty && keys.length != rows.length) {
      throw StateError(
        'the $title sheet has ${rows.length} rows and ${keys.length} member '
        // sheet: deliberately English - a guard's own message, never printed.
        'keys: a row with no key of its own prints a dash beside a total that '
        'counted it',
      );
    }
  }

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
        // A family whose every line was refused still has something to say:
        // the reasons. An empty table with no words is a page that lost the
        // building.
        return r.beams.isNotEmpty || r.beamRefusals.isNotEmpty;
      case ElementFamily.footings:
        return (r.footings?.results.isNotEmpty ?? false) ||
            (r.footings?.skipped.isNotEmpty ?? false);
      case ElementFamily.pileCaps:
        return r.pileCaps?.caps.isNotEmpty ?? false;
      case ElementFamily.stairs:
        return r.stairDetail != null;
      case ElementFamily.tieBeams:
        return r.tieBeams?.runs.isNotEmpty ?? false;
      case ElementFamily.walls:
        // A family that was refused still has something to say: the reasons.
        // An empty table with no words is a page that lost the building.
        return r.walls.isNotEmpty || r.wallRefusals.isNotEmpty;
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
    ElementFamily.walls => 'Walls',
  });

  /// Why this family has no sheet, when the project holds the inputs for one.
  ///
  /// Null when the engineer has not touched the family: an index of modules
  /// nobody filled in reads as a set that lost them, and the sheet is not where
  /// the app reports its own gaps. A sentence here means the project asked for
  /// this family and the chain could not design it, which is the reader's
  /// business before he signs the page.
  String? absentIn(ProjectReading r, Project p, String lang) {
    if (presentIn(r)) return null;
    switch (this) {
      case ElementFamily.slab:
        // The slab's own reader answers this one, and the set already asks it.
        return null;
      case ElementFamily.columns:
        if (!r.grades.complete) {
          return docTrf(lang, 'the grades are not entered: {0}', <String>[
            r.grades.unset.join(', '),
          ]);
        }
        final List<String> unanalysed =
            r.columns?.unanalysed ?? const <String>[];
        if (unanalysed.isNotEmpty) {
          return docTrf(
            lang,
            'the frame gave no moment to {0} column(s), so none is designed',
            <String>['${unanalysed.length}'],
          );
        }
        return docTr(lang, 'the column design produced no group');
      case ElementFamily.beams:
        return docTr(
          lang,
          'no beam line carries a design load, so no beam is designed',
        );
      case ElementFamily.footings:
        // The design's own list when there is a design, and the reading's when
        // there is none: a project whose grades are missing designs no footing,
        // and the sheet used to say "the footing design produced no pad" - a
        // sentence about the outcome of a design that never ran.
        final List<String> missing =
            r.footings?.missing ?? r.footingsMissing;
        if (missing.isNotEmpty) {
          return docTrf(lang, 'the footings are short of: {0}', <String>[
            missing.join(', '),
          ]);
        }
        return docTr(lang, 'the footing design produced no pad');
      case ElementFamily.pileCaps:
        if (!(p.has('pileCap', 'pileCount') || p.has('pileCap', 'thickness'))) {
          return null;
        }
        return docTr(lang, 'a pile cap is entered and none is designed');
      case ElementFamily.stairs:
        // The reading's own model is the statement about what the plan marks.
        // Asking the project's keys alone lost a stair a plan had marked and
        // the index said nothing about it - a family that vanishes reads as a
        // building without one.
        final bool inModel =
            r.model?.stairI != null && r.model?.stairJ != null;
        final bool inProject =
            p.maybeNumber('model', 'stairI') != null &&
            p.maybeNumber('model', 'stairJ') != null;
        if (!inModel && !inProject) return null;
        if (inModel && !(r.model?.hasStair ?? false)) {
          // Marked, and the mark is not a bay of this grid. The stair is not
          // missing from the building; it is missing from the grid, and the
          // index has to say which.
          return docTr(
            lang,
            'the stair is marked on a bay this grid does not have, so no '
                'stair is designed',
          );
        }
        return docTr(
          lang,
          'the plan marks a stair bay and the stair is not detailed',
        );
      case ElementFamily.tieBeams:
        if ((r.footings?.results.isEmpty ?? true)) return null;
        return docTr(lang, 'the ties between the pads are not designed');
      case ElementFamily.walls:
        // A building with no wall is not a building whose walls were lost.
        if (r.wallRefusals.isNotEmpty) return r.wallRefusals.first;
        return null;
    }
  }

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
        final List<({String id, String key, List<String> args})> refused =
            r.slabPanels.refusedPanels;
        return FamilySheet(
          title: titleIn(lang),
          headers: <String>[
            docTr(lang, 'Panel'),
            docTr(lang, 'Short span, m'),
            docTr(lang, 'Long span, m'),
            docTr(lang, 'Thickness, mm'),
            docTr(lang, 'Design'),
          ],
          // The last column carries a sentence when a panel is refused, so it
          // is wider than a word like "computed" needs. The two quantity
          // columns are the bill's, added on the page rather than here, and
          // the five above leave them their room: a table wider than the page
          // is a table that paints its last column past the margin.
          widths: const <double>[50, 58, 58, 58, 116],
          keys: <String?>[
            for (final SlabPanelRow s in panels) s.id,
            for (final ({String id, String key, List<String> args}) _ in refused)
              null,
          ],
          quantities: familyQuantitiesOf(
            board: r.board,
            concretePartId: 'slabs',
            steelElement: 'Slabs',
            concreteByMember: <String, double?>{
              for (final SlabPanelRow s in panels)
                s.id: concreteOfMember(r.rows, 'slabs', 'slab_${s.id}'),
            },
            steelByMember: steelByMember(r.board, 'Slabs'),
          ),
          rows: <List<String>>[
            for (final SlabPanelRow s in panels)
              <String>[
                s.id,
                s.shortM.toStringAsFixed(2),
                s.longM.toStringAsFixed(2),
                s.thicknessMm.toStringAsFixed(0),
                computed,
              ],
            // A panel the engine refused is a row with its reason. It used to
            // be no row at all, and a sheet that leaves a panel out looks
            // complete: the reader counts four rows, the building has five
            // panels, and nothing says so.
            for (final ({String id, String key, List<String> args}) f
                in refused)
              <String>[f.id, '—', '—', '—', docTrf(lang, f.key, f.args)],
          ],
          verdicts: <String>[
            for (final SlabPanelRow _ in panels) 'ARITHMETIC: $computed',
            for (final ({String id, String key, List<String> args}) _
                in refused)
              'REVIEW: ${docTr(lang, 'refused')}',
          ],
          note: docTr(
            lang,
            refused.isEmpty
                ? 'every panel the project holds, designed on its own numbers; '
                      'the sheet for one panel carries the moments, the steel '
                      'and the checks'
                : 'every panel the project holds: the ones designed on their '
                      'own numbers, and the ones the design refused with the '
                      'reason it gave; the sheet for one panel carries the '
                      'moments, the steel and the checks',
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
          // Seven columns and the bill's two in a page's width: the headings
          // wrap rather than run into the column beside them.
          widths: const <double>[54, 52, 44, 46, 46, 46, 50],
          keys: <String?>[for (final ColumnGroupResult g in groups) g.code],
          quantities: familyQuantitiesOf(
            board: r.board,
            concretePartId: 'columns',
            steelElement: 'Columns',
            concreteByMember: <String, double?>{
              for (final ColumnGroupResult g in groups)
                g.code: concreteOfMember(r.rows, 'columns', 'column_${g.code}'),
            },
            steelByMember: steelByMember(r.board, 'Columns'),
          ),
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
                  : 'REVIEW: ${docTr(lang, 'the column section did not settle: it was still being enlarged when the sizing stopped')}',
          ],
          // The moment on this sheet is the column line's envelope, and a
          // reader who compares two bands of one column sees the same number
          // twice and asks why. The sentence is the answer, on the sheet, where
          // the question is asked.
          reasons: <String>[
            for (final ColumnGroupResult g in groups)
              if (g.convergenceNoteKey != null)
                '${g.code}: ${docTrf(lang, g.convergenceNoteKey!, g.convergenceNoteArgs)}',
          ],
          note: docTr(
            lang,
            'one row per column group the frame gave a moment to; a column the '
            'analysis did not reach is not on this sheet and is named on the '
            'checks page. M_d is the envelope of the column line, not the storey '
            'the band stands on, so two bands of one column can print one moment',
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
          widths: const <double>[66, 62, 62, 62, 60, 56],
          keys: <String?>[
            for (final ({BeamLine line, BeamLineDesign design}) b in r.beams)
              b.line.name,
          ],
          quantities: familyQuantitiesOf(
            board: r.board,
            concretePartId: 'beams',
            steelElement: 'Beams',
            // A line's concrete is one bill row per span, and its steel is the
            // mark the bar schedule cut: the two are looked up the way the bill
            // wrote them, not re-measured from the model here.
            concreteByMember: <String, double?>{
              for (final ({BeamLine line, BeamLineDesign design}) b in r.beams)
                b.line.name: concreteOfBeamLine(r.rows, b.line.name),
            },
            steelByMember: steelByMember(r.board, 'Beams'),
          ),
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
          reasons: <String>[
            for (final ({BeamLine line, String key, List<String> args}) f
                in r.beamRefusals)
              '${f.line.name}: ${docKeyf(lang, f.key, f.args)}',
          ],
          note: docTr(
            lang,
            r.beamRefusals.isEmpty
                ? 'one row per beam line the model draws, flexure and shear '
                      'from the line its own load was applied to'
                : 'one row per beam line the model designs; a line the design '
                      'refused is named under the table with the reason it gave',
          ),
        );

      case ElementFamily.footings:
        final List<FootingResult> results =
            r.footings?.results ?? const <FootingResult>[];
        final String? lateral = r.footings?.lateralRefusalKey == null
            ? null
            : docTrf(
                lang,
                r.footings!.lateralRefusalKey!,
                r.footings!.lateralRefusalArgs,
              );
        return FamilySheet(
          preamble: lateral,
          title: titleIn(lang),
          headers: <String>[
            docTr(lang, 'Column'),
            docTr(lang, 'Base, m'),
            docTr(lang, 'Depth, mm'),
            docTr(lang, 'Pressure, kPa'),
            docTr(lang, 'A_s B, mm²'),
            docTr(lang, 'A_s L, mm²'),
          ],
          widths: const <double>[50, 58, 52, 58, 50, 50],
          keys: <String?>[
            for (final FootingResult f in results) f.code,
            for (final FootingSkipped _
                in r.footings?.skipped ?? const <FootingSkipped>[])
              null,
          ],
          // The pad's own reinforced concrete, which is the bill's line for it:
          // the blinding under it is the bill's separate line and is not folded
          // into a pad's figure, because the two are different concrete.
          quantities: familyQuantitiesOf(
            board: r.board,
            concretePartId: 'footings_rc',
            steelElement: 'Footings',
            concreteByMember: <String, double?>{
              for (final FootingResult f in results)
                f.code: concreteOfMember(
                  r.rows,
                  'footings_rc',
                  'footing_${f.code}',
                ),
            },
            steelByMember: steelByMember(r.board, 'Footings'),
          ),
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
          reasons: <String>[
            for (final FootingSkipped s
                in r.footings?.skipped ?? const <FootingSkipped>[])
              '${s.column}: ${[for (final FootingReason reason in s.reasons) docTrf(lang, reason.key, reason.args)].join(' ')}',
          ],
          note:
              docTr(
                lang,
                (r.footings?.skipped.isEmpty ?? true)
                    ? 'one row per column pad, sized on the bearing pressure the '
                          'soil report states'
                    : 'one row per column pad the design sized; a pad it refused '
                          'is named under the table with the reason it gave',
              ) +
              ' ' +
              // The bill keeps the blinding under the pads on a line of its own,
              // because it is a different concrete. The sheet's total is the
              // reinforced pads, and a reader who adds the two bill lines and
              // gets a bigger number is owed the reason on the page.
              docTr(
                lang,
                'the concrete total is the reinforced pads; the blinding under '
                    'them is the bill\'s own line',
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
          widths: const <double>[52, 56, 56, 44, 50],
          keys: <String?>[for (final PileCapAtColumn c in caps) c.column],
          // The bill weighs the cap as one line, and today it has no line at
          // all: the cap the model designs is not the cap the bill is handed.
          // Both columns print the word rather than a zero, and the total says
          // the same thing the rows do.
          quantities: familyQuantitiesOf(
            board: r.board,
            concretePartId: 'pile_cap',
            // sheet: deliberately English - the bill's own id for the family,
            // not a label: it is looked up, never printed.
            steelElement: 'Pile cap',
            concreteByMember: <String, double?>{
              for (final PileCapAtColumn c in caps) c.column: null,
            },
            steelByMember: const <String, double?>{},
          ),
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
          reasons: <String>[
            for (final (String, String) pair
                in r.pileCaps?.refused ?? const <(String, String)>[])
              '${pair.$1}: ${pair.$2}',
            if (r.pileCaps?.refusal != null) r.pileCaps!.refusal!,
            for (final String m in r.pileCaps?.missing ?? const <String>[]) m,
          ],
          note: docTr(
            lang,
            (r.pileCaps?.refused.isEmpty ?? true)
                ? 'one row per column on a cap, from the piles the project states'
                : 'one row per column on a cap the design sized; a cap it '
                      'refused is named under the table with the reason it gave',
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
        if (d.refused) {
          // The engine already wrote the sentence and names the limit that
          // refused the stair. It goes on the page: a sheet that says "refused"
          // and nothing else is a page that decided something and will not say
          // what.
          return FamilySheet(
            title: titleIn(lang),
            headers: const <String>[],
            rows: const <List<String>>[],
            note: docTr(
              lang,
              'the stair the plan marks, refused by the room it has',
            ),
            refusal: d.refusal ?? docTr(lang, 'the reason is not recorded'),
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
          widths: const <double>[50, 46, 44, 42, 52],
          // One row, and it is the whole stair: its figures are the family's,
          // which is why the key is the family's own and not a member's.
          keys: const <String?>['*'],
          quantities: familyQuantitiesOf(
            board: r.board,
            concretePartId: 'stair',
            steelElement: 'Stair',
            concreteByMember: <String, double?>{
              '*': concreteOfPart(r.rows, 'stair'),
            },
            steelByMember: <String, double?>{
              '*': steelOfFamily(steelByMember(r.board, 'Stair')),
            },
          ),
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

      case ElementFamily.walls:
        final List<WallDesign> walls = r.walls;
        return FamilySheet(
          title: titleIn(lang),
          headers: <String>[
            docTr(lang, 'Wall'),
            docTr(lang, 'Length, m'),
            docTr(lang, 'Thickness, mm'),
            docTr(lang, 'Height, m'),
          ],
          widths: const <double>[46, 50, 54, 50],
          keys: <String?>[for (final WallDesign w in walls) w.input.id],
          quantities: familyQuantitiesOf(
            board: r.board,
            concretePartId: 'walls',
            // sheet: deliberately English - the bill's own id for the family,
            // not a label: it is looked up, never printed.
            steelElement: 'Walls',
            concreteByMember: const <String, double?>{},
            steelByMember: steelByMember(r.board, 'Walls'),
          ),
          rows: <List<String>>[
            for (final WallDesign w in walls)
              <String>[
                w.input.id,
                ((w.input.length ?? 0) / 1000.0).toStringAsFixed(2),
                (w.input.t ?? 0).toStringAsFixed(0),
                ((w.input.height ?? 0) / 1000.0).toStringAsFixed(2),
              ],
          ],
          note: docTr(
            lang,
            'one row per wall the plan draws; the concrete and the steel are '
            'the family\'s, read from the bill',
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
          widths: const <double>[50, 50, 50, 58, 50, 40],
          keys: <String?>[for (final TieBeamRun t in runs) t.id],
          // The bill measures the ties one run at a time in concrete and as one
          // line in steel: the steel column says so rather than splitting a
          // number the engine never split.
          quantities: familyQuantitiesOf(
            board: r.board,
            concretePartId: 'tie_beams',
            // sheet: deliberately English - the bill's own id for the family,
            // not a label: it is looked up, never printed.
            steelElement: 'Tie beams',
            concreteByMember: <String, double?>{
              for (final TieBeamRun t in runs)
                t.id: concreteOfMember(r.rows, 'tie_beams', 'tie_${t.id}'),
            },
            steelByMember: const <String, double?>{},
          ),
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
          reasons: <String>[
            // The design's own refusal first: a family the engine will not
            // size has no runs, and a sheet that prints the reasons of the
            // pairs and the missing inputs would print nothing at all - a
            // blank table under a heading, which reads as a family with no
            // ties in the building.
            if (r.tieBeams?.refusal != null) r.tieBeams!.refusal!,
            for (final (String, String) pair
                in r.tieBeams?.refused ?? const <(String, String)>[])
              '${pair.$1}: ${pair.$2}',
            for (final String m in r.tieBeams?.missing ?? const <String>[]) m,
          ],
          note: docTr(
            lang,
            (r.tieBeams?.refusal != null)
                ? 'the tie-beam design was refused: the reason is printed '
                      'under the table, and no bar in this family is a design'
                : (r.tieBeams?.refused.isEmpty ?? true)
                ? 'the ties between the pads, one row per run'
                : 'one row per tie run the design sized; a run it refused is '
                      'named under the table with the reason it gave',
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
  if (sheet.rows.isEmpty && sheet.refusal == null && sheet.reasons.isEmpty) {
    return null;
  }
  return SetMember(
    title: sheet.title,
    // A refused family prints a page, and the page is the refusal. Without this
    // the index listed it as an ordinary member with a page number, so the
    // cover promised a table and the page delivered a sentence: the index is
    // the one place a reader looks to see what the file holds.
    // A family whose every element was refused has no table either: its page
    // is the reasons, and the index row that named it without one promised a
    // table the page does not hold. The first reason is the engine's own
    // sentence, and the rest are on the sheet.
    reason: sheet.refusal ??
        (sheet.rows.isEmpty && sheet.reasons.isNotEmpty
            ? sheet.reasons.first
            : ''),
    // The member's subtitle is the element it is about - the index prints it in
    // its own column beside the page number. It carried the project's name,
    // which is the same on every row and already stands at the top of the
    // cover: one column of one repeated name, and the name printed through a
    // path that did not shape it. The count is what a reader wants there.
    subtitle: sheet.rows.isEmpty ? '' : '${sheet.rows.length}',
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
  // Before anything is drawn: a table whose cells and headings disagree is a
  // sheet that reads as a table and lies, so it does not reach the paper.
  sheet.verifyShape();
  // A family with nothing tabulated has no table: the reasons are the sheet.
  if (sheet.rows.isEmpty) {
    return ReportShell.page(
      f: f,
      lang: lang,
      member: sheet.title,
      subtitle: docTr(lang, 'one sheet for the whole family'),
      projectName: project.name,
      revision: 'A',
      date: date ?? DateTime.now(),
      isDemo: false,
      meta: const <(String, String)>[],
      flow: <pw.Widget>[
        if (sheet.refusal != null)
          ReportShell.cell(f, lang, sheet.refusal!, 470)
        else
          for (final String line in sheet.reasons)
            ReportShell.cell(f, lang, line, 470),
      ],
      drawing: (double h) => pw.SizedBox.shrink(),
      showDrawing: false,
      note: sheet.note,
      documentTitle: sheet.title,
      sheetNumber: sheetNumber,
      sheetCount: sheetCount,
    );
  }

  // A refused family has no table: the engine's sentence is the sheet.
  if (sheet.refusal != null) {
    return ReportShell.page(
      f: f,
      lang: lang,
      member: sheet.title,
      subtitle: docTr(lang, 'one sheet for the whole family'),
      projectName: project.name,
      revision: 'A',
      date: date ?? DateTime.now(),
      isDemo: false,
      meta: const <(String, String)>[],
      flow: <pw.Widget>[ReportShell.cell(f, lang, sheet.refusal!, 470)],
      drawing: (double h) => pw.SizedBox.shrink(),
      showDrawing: false,
      note: sheet.note,
      documentTitle: sheet.title,
      sheetNumber: sheetNumber,
      sheetCount: sheetCount,
    );
  }

  // The family's own columns, and then the bill's two: how much concrete the
  // family is and how much steel it carries. The sheet printed every bar of
  // every member and neither of the two numbers a client prices from, and the
  // bill held both the whole time.
  final FamilyQuantities? q = sheet.quantities;
  final String notMeasured = docTr(lang, 'not measured');
  MemberQuantity memberAt(int i) => q == null
      ? const MemberQuantity()
      : q.of(sheet.keys.isEmpty ? null : sheet.keys[i]);
  String cell(double? value, int decimals) =>
      value == null ? notMeasured : fmtNum(value, decimals);

  final List<String> headers = <String>[
    ...sheet.headers,
    docTr(lang, 'Concrete, m³'),
    docTr(lang, 'Steel, kg'),
  ];
  final List<List<String>> table = <List<String>>[
    for (int i = 0; i < sheet.rows.length; i++)
      <String>[
        ...sheet.rows[i],
        cell(memberAt(i).concreteM3, 2),
        cell(memberAt(i).steelKg, 1),
      ],
  ];
  // The total is the bill's own line for the family, printed once under the
  // members it is made of. The family's own columns have no total - a sum of
  // bar diameters is not a quantity - so they carry a dash.
  final List<String> total = <String>[
    docTr(lang, 'Total'),
    for (int c = 1; c < sheet.headers.length; c++) '—',
    cell(q?.concreteM3, 2),
    cell(q?.steelKg, 1),
  ];
  final List<double> ownWidths = sheet.widths.length == sheet.headers.length
      ? sheet.widths
      : <double>[92, ...List<double>.filled(sheet.headers.length - 1, 62)];
  final List<double> widths = <double>[...ownWidths, 62, 58];

  // A column whose every row says the same word is not information: on a
  // column sheet twenty-four rows reading "computed" is a column of noise
  // where a verdict belongs. It is dropped, and the header with it, so the
  // sheet carries only what differs from row to row.
  // A number that is the same on every row is a fact about the family - every
  // beam detailed at 200 mm - and it stays. A word that is the same on every
  // row is a column of one status, and that is the column that goes.
  // The two quantity columns are never dropped: a column of "not measured" is
  // the sheet's most important sentence when the bill has nothing to weigh.
  bool informative(int c) {
    final Set<String> values = table.map((List<String> r) => r[c]).toSet();
    if (values.length > 1) return true;
    final String only = values.first;
    return !RegExp(r'[A-Za-z\u0600-\u06FF]').hasMatch(only);
  }

  final List<int> keep = <int>[
    0,
    for (int c = 1; c < sheet.headers.length; c++)
      if (informative(c)) c,
    sheet.headers.length,
    sheet.headers.length + 1,
  ];
  final List<String> keptHeaders = <String>[
    for (final int c in keep) headers[c],
  ];
  final List<List<String>> rows = <List<String>>[
    for (final List<String> row in table)
      <String>[for (final int c in keep) row[c]],
  ];
  final List<double> columns = <double>[for (final int c in keep) widths[c]];

  // One sentence, and only when there is something to say: what a dash in a
  // quantity column means, and why a total can be a dash itself. A sheet that
  // printed a dash and no words is a sheet that decided something and will not
  // say what.
  bool anyMemberUnmeasured = false;
  for (int i = 0; i < sheet.rows.length; i++) {
    if (memberAt(i).concreteM3 == null || memberAt(i).steelKg == null) {
      anyMemberUnmeasured = true;
      break;
    }
  }
  final String? quantityNote = q == null
      ? docTr(
          lang,
          'the bill has no line for this family: nothing of it was weighed, '
              'and the two columns say so rather than printing a zero',
        )
      : (q.concreteM3 == null || q.steelKg == null)
      ? docTr(
          lang,
          'the bill has no line for one of these two columns: the total says '
              'so rather than counting nothing as zero',
        )
      : anyMemberUnmeasured
      ? docTr(
          lang,
          'a member marked "not measured" has no figure of its own in the '
              'bill: the family total is the bill\'s line, and it holds what '
              'the bill could weigh',
        )
      : null;

  final List<pw.Widget> flow = <pw.Widget>[
    if (sheet.preamble != null) ...<pw.Widget>[
      ReportShell.cell(f, lang, sheet.preamble!, 470),
      pw.SizedBox(height: 6),
    ],
    pw.Row(
      children: <pw.Widget>[
        ReportShell.cell(
          f,
          lang,
          keptHeaders.first,
          columns.first,
          bold: true,
        ),
        for (int c = 1; c < keptHeaders.length; c++)
          ReportShell.cell(
            f,
            lang,
            keptHeaders[c],
            columns[c],
            bold: true,
          ),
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
    // The table closes with the rule it opens with: with one under the header
    // and none under the last row the block stopped mid-air.
    pw.Container(height: 0.6, color: ReportShell.rule),
    // The family's total, in the bill's own numbers, under the members it is
    // the sum of: a sheet of rows with no total is a sheet the reader has to
    // add up himself, and the number he arrives at is his own.
    pw.Row(
      children: <pw.Widget>[
        for (int c = 0; c < keep.length; c++)
          ReportShell.cell(f, lang, total[keep[c]], columns[c], bold: true),
      ],
    ),
    if (quantityNote != null) ...<pw.Widget>[
      pw.SizedBox(height: 4),
      ReportShell.cell(f, lang, quantityNote, 470),
    ],
    pw.Container(height: 0.6, color: ReportShell.rule),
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
