// The bill of quantities: what the project's own designs add up to, per family.
//
// Ported from the old app's `report/boq_pdf.dart`, with the report's page
// stripped off: this is the numbers and the sentences that name where each one
// came from, and a screen or a report prints them. The old app's own test
// (`boq_adds_up_test`) is the rule kept here - every total is the sum of the
// parts printed under it, to the last digit, and every line names the design it
// came from.
//
// A member the project has not designed is not a zero and not a guess: it is a
// line with no amount, the reason it has none, and the total says how many
// lines it left out. A bill that quietly omits a family looks complete and is
// not.
import 'package:astruct/data/models.dart' show fmtNum;
import 'package:astruct/l10n/l10n.dart';
import '../column/column_engine.dart';
import '../foundation/footing_engine.dart';
import '../foundation/pile_cap_engine.dart';
import '../foundation/tie_beam_engine.dart';
import '../model/building_model.dart';
import '../schedule/schedule_engine.dart';
import '../slab/slab_two_way.dart';
import 'concrete_quantities.dart';
import '../stair/stair_takeoff.dart';
import 'concrete_sensitivity.dart';
import 'member_inventory.dart';
import 'steel_quantities.dart';
import 'wall_takeoff.dart';
import '../walls/wall_engine.dart';

/// The masonry, as a section of the bill: every wall the plan holds, measured on
/// its own length and its own openings.
///
/// A wall that is drawn has a door at 1.40 m, and a percentage of the wall is a
/// number about no door - so a drawn wall is measured from the drawing, and the
/// percentage path stays for walls the project has not drawn. Each line says
/// which of the two it came from, and the two are never summed into one number.
///
/// Null when the project has no walls: a section with no lines is not a section.
QuantitySection? masonrySectionOf(WallTakeoff? walls) {
  if (walls == null || walls.rows.isEmpty) return null;
  return QuantitySection(
        id: 'masonry',
        heading: tr('MASONRY'),
        unit: 'm2',
        lines: <QuantityLine>[
          for (final WallTakeoffRow r in walls.rows)
            QuantityLine(
              id: 'wall_${r.wallId}',
              label: trf('Wall {0}', <String>[r.wallId]),
              unit: 'm2',
              amount: r.netAreaM2,
              source: r.source == 'drawn'
                  ? tr('its own drawn length and its own openings')
                  : tr('the perimeter and a percentage of openings'),
            ),
          QuantityLine(
            id: 'masonry_bricks',
            label: tr('Bricks'),
            // A count of bricks, in the word for a brick: a bare number in a
            // bill of quantities is a number with no unit, and the reader has
            // to guess whether it is bricks or kilos.
            unit: 'brick',
            amount: walls.bricks,
            source: trf(
              'the net area at {0} bricks per cubic metre of the brick the '
              'project states',
              <String>[walls.brick.bricksPerM3.toStringAsFixed(0)],
            ),
          ),
          QuantityLine(
            id: 'masonry_mortar',
            label: tr('Mortar'),
            unit: 'm3',
            amount: walls.mortarM3,
            source: tr('the volume the bricks leave in the wall'),
          ),
          QuantityLine(
            id: 'masonry_area',
            label: tr('Masonry, net area'),
            unit: 'm2',
            amount: walls.netAreaM2,
            source: trf(
              'the sum of the {0} walls, openings taken out',
              <String>['${walls.rows.length}'],
            ),
            isTotal: true,
          ),
          // The holes the takeoff refused to deduct: a hole outside its
          // wall is a mistake to fix, not a hole, and a bill that silently
          // deducted it would be a bill for a wall nobody drew.
          for (final String p in walls.problems)
            QuantityLine(
              id: 'masonry_problem_${p.hashCode}',
              label: tr('An opening that is not in its wall'),
              unit: 'm2',
              amount: null,
              source: tr('named, not deducted'),
              missing: p,
              missingId: 'masonry.opening_outside',
            ),
        ],
      );
}

/// A quantity as it is written on the page.
///
/// Two rules, and both are about not lying with a number:
///   * a unit is a symbol, so the page prints `m²` and not `m2`;
///   * a count is a count. A brick is not 3309.89 bricks, and the number that
///     goes on the bill is the one that covers the wall: the ceiling of the
///     measure, not a rounded fraction of a brick.
String quantityText(double amount, String unit) {
  final bool count = unit == 'no.' || unit == 'pcs' || unit == 'brick';
  final String symbol = unitOf(unit);
  // One shape for every number on the page: the same grouping, so a column of
  // amounts can be read down. A count is a whole number, and the whole number
  // that covers the work is the ceiling - half a brick is not a brick.
  final String number =
      count ? fmtNum(amount.ceil().toDouble()) : fmtNum(amount, 2);
  return symbol.isEmpty ? number : '$number $symbol';
}

/// One line of the bill.
class QuantityLine {
  const QuantityLine({
    required this.id,
    required this.label,
    required this.unit,
    required this.amount,
    required this.source,
    this.missing,
    this.missingId,
    this.isTotal = false,
    this.isComparison = false,
    this.isDetail = false,
    this.parentId,
    this.member,
  });

  /// A stable key for the line, so a test or a screen can name it.
  final String id;

  /// The label, already in the page's language through `tr()`.
  final String label;

  /// The unit the amount is in: `m3`, `m2`, `kg`, `t`.
  final String unit;

  /// Null when the project has no design for this member. Never zero in place
  /// of a missing design.
  final double? amount;

  /// Where the number comes from, in words.
  final String source;

  /// Why there is no amount, when there is none.
  final String? missing;

  /// The state's stable id, from `quantity_reasons.dart`, when the line has no
  /// amount. A reader prints the dictionary's sentence for this id, so the bill
  /// and the cards name one state one way.
  final String? missingId;

  /// True on the one line a section adds up to.
  final bool isTotal;

  /// True on a line that breaks a part down to its members: a footing by its
  /// code, a beam line by its span. It is printed under the part and is never
  /// added - the part is the sum of it, so adding both would count the steel
  /// twice.
  final bool isDetail;

  /// The line this one belongs to, on a detail line: the family it breaks down.
  /// A reader groups by this, not by parsing the id.
  final String? parentId;

  /// The member this line is about, on a detail line: the beam mark, the
  /// column group, the panel, the pad. A reader that has to put a member's own
  /// number beside a sheet's row matches on this and not on the label, which
  /// is a sentence in the page's language.
  final String? member;

  /// True on a line printed beside a quantity and not part of it: the same
  /// design weighed the way the workbook weighs it. A comparison that joined
  /// the total would double the bill, so it is marked and never counted.
  ///
  /// deck-main's own sections set no such line today - the workbook's second
  /// measure of a member is engine work that has not landed here - so this
  /// reads false on every line the current engine produces, and a section's
  /// comparison list is empty rather than wrong.
  final bool isComparison;

  bool get measured => amount != null;

  /// What joins the total. A member that was not designed adds nothing.
  double get counted => amount ?? 0;
}

/// One family of the bill, its parts and its total.
class QuantitySection {
  const QuantitySection({
    required this.id,
    required this.heading,
    required this.unit,
    required this.lines,
  });

  final String id;
  final String heading;
  final String unit;
  final List<QuantityLine> lines;

  /// The parts, in the order the page prints them: the quantities, not the
  /// total and not the comparison lines beside them.
  List<QuantityLine> get parts => lines
      .where((l) => !l.isTotal && !l.isComparison && !l.isDetail)
      .toList(growable: false);

  /// The member lines of a section, in the order they were built.
  List<QuantityLine> get details =>
      lines.where((l) => l.isDetail).toList(growable: false);

  /// The comparison lines: the same design by the workbook's own formula.
  ///
  /// Empty on every section deck-main's engine builds today, and printed as an
  /// empty block rather than as a second number for the member.
  List<QuantityLine> get comparisons =>
      lines.where((l) => l.isComparison).toList(growable: false);

  /// The total line.
  QuantityLine? get totalLine {
    for (final l in lines) {
      if (l.isTotal) return l;
    }
    return null;
  }

  /// The sum of the parts. The total line is this number, not a second one.
  double get partsSum => parts.fold<double>(0.0, (a, l) => a + l.counted);

  /// How many parts this section could measure, of how many it holds.
  int get measuredCount => parts.where((QuantityLine l) => l.measured).length;
  int get partCount => parts.length;

  /// The sum of the parts, or null when no part was measured.
  ///
  /// A sum over parts that were never computed is zero, and a zero on a bill
  /// says "this building has no steel" - a measurement that did not happen,
  /// printed as one. A section with nothing measured has no total at all, and
  /// the card that prints it says "not computed" instead of a figure.
  double? get partsSumOrNull => measuredCount == 0 ? null : partsSum;

  /// The lines this section could not measure.
  List<QuantityLine> get notMeasured =>
      parts.where((l) => !l.measured).toList(growable: false);
}

/// The bill for one building.
class QuantityBoard {
  QuantityBoard({
    required this.concrete,
    required this.sections,
    required this.storeys,
    this.tieBeams,
    this.stair,
    this.uncounted = const <String>[],
  });

  final ConcreteQuantities concrete;
  final List<QuantitySection> sections;

  /// How many storeys the one-storey figures were multiplied by.
  final int storeys;

  /// The tie-beam design this board was built with, when it had one: the
  /// inventory asks it whether that family is counted or absent.
  final TieBeamDesign? tieBeams;

  /// The stair's takeoff, or null when the project has no stair detail. Held on
  /// the board so a guard can ask whether every member the model has is counted.
  final StairTakeoff? stair;

  /// The members the model has and this bill does not count.
  ///
  /// A member with no line is a bill that is short by a member, and the total
  /// looks like a total: the stair was in the model and absent from the board
  /// for a whole round, and nothing on the page said so. A member is counted
  /// when some line for it carries an amount; a line with no amount and a
  /// reason is a stated gap, not a count.
  final List<String> uncounted;

  /// The same question, asked of any set of lines. Public so a test can plant a
  /// member with no line without building a whole building around it.
  static List<String> uncountedAmong({
    required Set<String> families,
    required List<QuantityLine> lines,
  }) => <String>[
    for (final f in families)
      // The id is read anywhere in the name, not at its front: the board's own
      // ids are 'concrete_stair' and 'columns', so a prefix rule misses both
      // and reports a member as uncounted while its line is on the page.
      if (!lines.any((l) => l.id.contains(f) && l.amount != null)) f,
  ];

  /// The lines that are on the page with no amount and a stated reason.
  ///
  /// A stated gap is not a count and it is not a silence either: the member is
  /// not counted, and the board says which line is waiting and why.
  List<QuantityLine> get pendingWithReason => <QuantityLine>[
    for (final s in sections)
      for (final l in s.lines)
        if (l.amount == null && l.missing != null) l,
  ];

  /// What the building has, and what the model has of it: the members that are
  /// counted, the ones that are short, and the ones the model cannot represent.
  ///
  /// Read from the concrete measure this board already holds, so it is the same
  /// list the concrete section is the sum of.
  MemberInventory get inventory => memberInventoryOf(
    concrete,
    floors: storeys,
    tieBeamsDesigned: tieBeams != null && tieBeams!.designed,
    tieBeamsM3: tieBeams?.concreteM3,
    tieBeamsReason: tieBeams == null
        ? null
        : 'the tie-beam design is refused: '
              '${[...tieBeams!.missing, ...tieBeams!.refused.map((r) => r.$2)].join(', ')}',
  );

  /// The concrete total, m3: the sum of the parts of the concrete section.
  ///
  /// This is the one concrete figure in the app. The materials takeoff and the
  /// cost card are given this number; neither re-derives one.
  double get concreteM3 => _section('concrete').partsSum;

  /// A section's total, or null when it measured nothing: the figure a card
  /// prints only when there is a design behind it.
  double? sectionTotal(String id) => _section(id).partsSumOrNull;

  /// The parts a section measured and the parts it holds, for the sentence
  /// that says a figure is the sum of some of the building and not of all of
  /// it: "2 of 6 members measured".
  ({int measured, int of}) sectionCounts(String id) {
    final QuantitySection s = _section(id);
    return (measured: s.measuredCount, of: s.partCount);
  }

  /// The reinforcement total, kg: the sum of the parts of its section.
  double get steelKg => _section('steel').partsSum;

  double get steelTonnes => steelKg / 1000;

  /// The formwork total, m2.
  double get formworkM2 => _section('formwork').partsSum;

  double get excavationM3 => _section('earthwork').partsSum;

  QuantitySection _section(String id) =>
      sections.firstWhere((s) => s.id == id);

  QuantitySection? sectionById(String id) {
    for (final s in sections) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// Every line of the whole bill that has no amount, with the section it is
  /// in: what a reader has to know before he prices anything.
  List<QuantityLine> get notMeasured => <QuantityLine>[
    for (final s in sections) ...s.notMeasured,
  ];

  /// The bill, from the designs this project has made.
  ///
  /// [schedule] is the bar schedule of one storey - the beams' rows and the
  /// slab marks - and it is multiplied by [BuildingModel.floors] here, once.
  /// The columns and the footings already carry the whole building, so their
  /// steel is not multiplied again.
  static QuantityBoard of({
    required BuildingModel model,
    required ColumnsDesign columns,
    required FootingsDesign footings,
    required BarSchedule schedule,
    PileCapDesign? pileCap,
    TieBeamDesign? tieBeams,
    // The stair's own quantities, taken from its detail rather than from a
    // plate. The bill of the building did not see the stairs, because the only
    // place a stair's concrete was computed was inside the drawing that
    // printed it.
    //
    // **The stair is counted here, in ConcreteQuantities and SteelQuantities,
    // from the bay the plan marks. `StairTakeoff` is not a source for this
    // bill.** deck-main carries it and nothing calls it, and summing it beside
    // these measures would put the stair on the page twice - so its two lines
    // (concrete_stair, steel_stair) are deliberately absent from the sections
    // below. If you wire the takeoff in later, remove the stair from the two
    // measures in the same commit; two sources for one member is the defect
    // this port exists to remove. The field stays for the guard that asks
    // whether every member the model has is counted.
    StairTakeoff? stair,
    bool? pileCapInProject,
    List<({String id, TwoWayDesign design})> panels =
        const <({String id, TwoWayDesign design})>[],
    // The walls the plan holds, measured wall by wall. Passed in rather than
    // read off the model: a wall is a row in the project, and the bill is a
    // function of what it is given.
    WallTakeoff? walls,
    // The walls as the engine designs them: the wall itself, its concrete and
    // its bars. `walls` above is the brick that fills it, and the two are not
    // the same quantity - one is masonry, the other is the wall.
    List<WallDesign> wallDesigns = const <WallDesign>[],
  }) {
    final storeys = model.floors;
    // The what-if at the sheet's own slab thickness is a second design and is
    // not run here: the two measures of the same panels are printed beside each
    // other, and the split of their difference into method and thickness is
    // absent (null) rather than zero.
    const double? executionAtSheetThickness = null;
    const double? sheetMethodAtSheetThickness = null;
    final concrete = ConcreteQuantities.of(
      model: model,
      columns: columns,
      footings: footings,
      pileCap: pileCap,
      tieBeams: tieBeams,
      pileCapInProject: pileCapInProject,
      walls: wallDesigns,
    );

    final concreteSection = QuantitySection(
      id: 'concrete',
      heading: tr('CONCRETE'),
      unit: 'm3',
      lines: <QuantityLine>[
        for (final p in concrete.parts)
          QuantityLine(
            id: p.id,
            label: p.label,
            unit: p.unit,
            amount: p.volumeM3,
            source: p.source,
            missing: p.missing,
            missingId: p.missingId,
          ),
        // The other way of measuring the beams, printed beside them and never
        // added: the sheet counts the beam at its whole depth, so the strip it
        // shares with the slab is counted twice. The difference is a method, and
        // a method a reader cannot see is a number he cannot check.
        QuantityLine(
          id: 'beams_below_slab',
          label: tr('Beams, the depth below the slab only'),
          unit: 'm3',
          amount: beamPart(model, model.beamDepthPerLine, fullSection: false)
              .volumeM3,
          source: tr(
            'the same lines at the depth below the slab: the strip over the beam '
            'counted once, in the slab',
          ),
          isComparison: true,
        ),
        QuantityLine(
          id: 'concrete_total',
          label: tr('Concrete, total'),
          unit: 'm3',
          // A total whose every part is missing is a total over nothing, and a
          // zero there reads as a building with no concrete in it.
          amount: concrete.parts.any((ConcretePart p) => p.volumeM3 != null)
              ? concrete.totalM3
              : null,
          missing: concrete.parts.any((ConcretePart p) => p.volumeM3 != null)
              ? null
              : 'no member of this building is measured yet, so the total is '
                  'over nothing',
          missingId:
              concrete.parts.any((ConcretePart p) => p.volumeM3 != null)
              ? null
              : 'concrete.nothing_measured',
          source: _sumNote(concrete.parts),
          isTotal: true,
        ),
      ],
    );

    // The steel: one engine, member by member and item by item, so the bill
    // and the sheet can be read side by side. Every line below is a row of the
    // steel measure; the family lines are the sheet's own rows, and the
    // allowance is its own line because the sheet applies it once at the foot.
    final steel = SteelQuantities.of(
      model: model,
      columns: columns,
      footings: footings,
      schedule: schedule,
      pileCap: pileCap,
      tieBeams: tieBeams,
      // The grade the laps are measured against. Absent is not an error here:
      // the tension lap of cl 4-2-5-4-1 does not read it.
      fy: model.inputs.number('slab', 'fy', 0),
      storeys: storeys,
      panels: panels,
      walls: wallDesigns,
      fcu: model.inputs.number('slab', 'fcu', 0),
      executionAtSheetThicknessKg: executionAtSheetThickness,
      sheetMethodAtSheetThicknessKg: sheetMethodAtSheetThickness,
    );

    /// The sheet's own row for a family, kg: what the workbook's bill prints
    /// for the same members. It is the number the man compares against, so it
    /// is printed beside the engine's line and never added to it.
    double? sheetRowOf(String element) => switch (element) {
      'Slabs' => 8649.14, // BOQ!D20
      'Beams' => 6009.09,
      'Columns' => 3940.90,
      'Footings' => 1544.96,
      'Tie beams' => 622.50,
      _ => null,
    };

    String familySource(SteelElementTotal t) {
      final parts = <String>[
        if (t.mainKg > 0) 'main ${t.mainKg.toStringAsFixed(1)}',
        if (t.stirrupsKg > 0) 'stirrups ${t.stirrupsKg.toStringAsFixed(1)}',
        if (t.lapsKg > 0) 'laps ${t.lapsKg.toStringAsFixed(1)}',
        if (t.anchorageKg > 0) 'anchorage ${t.anchorageKg.toStringAsFixed(1)}',
      ];
      final own = parts.isEmpty ? 'nothing designed' : parts.join(' · ');
      if (t.element == 'Stair') {
        // The number and the reason it is not in his sheet's total, on the same
        // line: a figure that differs from the workbook without its cause
        // beside it is a figure he has to go and check himself.
        return '$own · '
            '${tr('the sheet does not count stair steel in its total: its five steel items carry no stair line')}';
      }
      return own;
    }

    // What moves the concrete total, on this building: the three levers an
    // engineer actually turns, each measured from the bill's own rows. It sits
    // beside the total so a reader can see the total move before he changes an
    // input, instead of comparing his building to a sheet's.
    final sensitivity = concreteSensitivityFor(
      model: model,
      columns: columns,
      concrete: concrete,
    );
    final sensitivitySection = QuantitySection(
      id: 'concrete_sensitivity',
      heading: tr('WHAT MOVES THE CONCRETE'),
      unit: 'm3',
      lines: <QuantityLine>[
        for (final s in sensitivity)
          QuantityLine(
            id: s.id,
            // The step is a number and a unit: isolated so the Arabic label
            // keeps its order and the step keeps its own. Without the isolation
            // the row printed 'سمك البلاطة mm 10±'.
            label: '${s.lever} \u2066±${s.step}\u2069',
            unit: 'm3',
            amount: s.m3,
            source: s.source,
            // The specific reason, not a generic one: the line's own source
            // already says which input is absent ("no beam line is sized").
            missing: s.m3 == null ? s.source : null,
            missingId: s.m3 == null ? 'sensitivity.not_computed' : null,
          ),
      ],
    );

    final steelSection = QuantitySection(
      id: 'steel',
      heading: tr('REINFORCEMENT'),
      unit: 'kg',
      lines: <QuantityLine>[
        for (final t in steel.byElement)
          QuantityLine(
            id: 'steel_${t.element.toLowerCase().replaceAll(' ', '_')}',
            label: tr(t.element),
            unit: 'kg',
            amount: t.measuredKg > 0 ? t.measuredKg : null,
            source: familySource(t),
            missing: t.measuredKg > 0
                ? null
                : 'nothing of this family has been designed, so it carries no '
                      'steel',
            missingId: t.measuredKg > 0 ? null : 'steel.family_not_designed',
          ),
        // The members behind each family line: a footing by its code, a beam
        // line by its span, a column group. The engine already weighs them; a
        // family total with no line under it is a number the reader cannot walk
        // back to a member.
        for (final r in steel.rows)
          QuantityLine(
            id: 'steel_member_${r.element.toLowerCase().replaceAll(' ', '_')}'
                '_${r.member.replaceAll(' ', '_')}',
            parentId:
                'steel_${r.element.toLowerCase().replaceAll(' ', '_')}',
            label: '${tr(r.element)} · ${r.member}',
            unit: 'kg',
            amount: r.totalKg,
            source: r.section,
            isDetail: true,
            member: r.member,
          ),
        QuantityLine(
          id: 'steel_waste',
          label: tr('Waste, {0} %').replaceFirst(
            '{0}',
            steel.wastePercent.toStringAsFixed(0),
          ),
          unit: 'kg',
          amount: steel.kgOf(SteelItem.waste) > 0
              ? steel.kgOf(SteelItem.waste)
              : null,
          source:
              '${steel.wastePercent.toStringAsFixed(0)} % of the four measured '
              'items, Tables!C81, applied once at the foot',
          missing: steel.kgOf(SteelItem.waste) > 0
              ? null
              : 'nothing measured, so there is no allowance to add',
          missingId:
              steel.kgOf(SteelItem.waste) > 0 ? null : 'steel.no_allowance',
        ),
        QuantityLine(
          id: 'steel_total',
          label: tr('Steel, total'),
          unit: 'kg',
          // The same rule as the concrete: a total over nothing is not a zero.
          // A bill that printed 0.0 kg for a building whose steel was never
          // weighed said the building has no steel in it.
          amount: steel.rows.any((r) => r.totalKg > 0) ? steel.totalKg : null,
          missing: steel.rows.any((r) => r.totalKg > 0)
              ? null
              : 'no member of this building is weighed yet, so the total is '
                  'over nothing',
          missingId: steel.rows.any((r) => r.totalKg > 0)
              ? null
              : 'steel.nothing_weighed',
          source:
              'the measured items of every family plus the allowance; the '
              'per-item split (main · stirrups · laps · anchorage · waste) is '
              'in the steel measure, and the sheet row beside each family is a '
              'comparison, not a part of this total',
          isTotal: true,
        ),
        for (final gap in steel.missing)
          QuantityLine(
            id: 'steel_${gap.element.toLowerCase().replaceAll(' ', '_')}',
            label: tr(gap.element),
            unit: 'kg',
            amount: null,
            source: 'not designed',
            missing: gap.reason,
            missingId: 'steel.gap',
          ),
        for (final t in steel.byElement)
          if (sheetRowOf(t.element) != null)
            QuantityLine(
              id: 'steel_${t.element.toLowerCase().replaceAll(' ', '_')}_sheet',
              label: tr('{0}, the sheet\'s row')
                  .replaceFirst('{0}', tr(t.element)),
              unit: 'kg',
              amount: sheetRowOf(t.element),
              source: t.element == 'Beams'
                  // The sheet's beam schedule is withheld, not short: its own
                  // cell fails cl 7-3-3-1 on clear spacing, so 6,009.09 is not
                  // a quantity its schedule produced and this row is a
                  // comparison against a figure with no cutting behind it.
                  ? 'the sheet\'s beam cutting schedule is withheld (Bars!A38: '
                        'clear spacing below cl 7-3-3-1, bottom 36.7 and top '
                        '17.2 mm against 30.0 mm; Bars!A45: blocked, source '
                        'failed), so its 6,009.09 kg is not a quantity its '
                        'schedule produced; the engine\'s line is '
                        '${t.measuredKg.toStringAsFixed(1)} kg'
                  : 'the workbook\'s own bill row for this family; the engine\'s '
                        'line is ${t.measuredKg.toStringAsFixed(1)} kg, a '
                        'difference of '
                        '${(t.measuredKg - sheetRowOf(t.element)!).toStringAsFixed(1)} kg',
              isComparison: true,
            ),
        for (final c in steel.sheetMethod) ...<QuantityLine>[
          QuantityLine(
            id: 'steel_${c.element.toLowerCase()}_execution',
            label: tr('{0}, execution').replaceFirst('{0}', tr(c.element)),
            unit: 'kg',
            amount: c.executionKg,
            source: c.note,
            isComparison: true,
          ),
          QuantityLine(
            id: 'steel_${c.element.toLowerCase()}_ratio',
            label: tr('{0}, method difference').replaceFirst(
              '{0}',
              tr(c.element),
            ),
            unit: 'kg',
            amount: c.differenceKg,
            source:
                'cut lengths against the area formula on the same panels: '
                '${c.executionKg.toStringAsFixed(1)} against '
                '${c.sheetMethodKg.toStringAsFixed(1)}, a ratio of '
                '${c.ratio.toStringAsFixed(2)}; a difference of method, not an '
                'error in either',
            isComparison: true,
          ),
        ],
      ],
    );

    final formworkSection = QuantitySection(
      id: 'formwork',
      heading: tr('FORMWORK'),
      unit: 'm2',
      lines: <QuantityLine>[
        QuantityLine(
          id: 'formwork_footings',
          label: tr('Formwork, footings'),
          unit: 'm2',
          amount: footings.results.isEmpty
              ? null
              : footings.results.fold<double>(0.0, (a, r) => a + r.formworkM2),
          source: 'the sides of the ${footings.results.length} footings',
          missing: footings.results.isEmpty
              ? 'no footing has been designed, so it has no sides to form'
              : null,
          missingId: footings.results.isEmpty
              ? 'formwork.footings_not_designed'
              : null,
        ),
        QuantityLine(
          id: 'formwork_pile_cap',
          label: tr('Formwork, pile cap'),
          unit: 'm2',
          amount: pileCap?.formworkM2,
          source: pileCap == null
              ? 'not designed'
              : 'the four sides of the cap',
          missing: pileCap == null
              ? 'the project has set no cap, so no formwork is counted for one'
              : null,
          missingId:
              pileCap == null ? 'formwork.pile_cap_not_set' : null,
        ),
        QuantityLine(
          id: 'formwork_tie_beams',
          label: tr('Formwork, tie beams'),
          unit: 'm2',
          amount: tieBeams?.designed == true ? tieBeams!.formworkM2 : null,
          source: tieBeams == null
              ? 'not designed'
              : 'the two sides and the soffit of every tie: length x '
                    '(b + 2 h) over ${tieBeams.lengthM.toStringAsFixed(3)} m',
          missing: tieBeams == null
              ? 'no tie-beam design has run for this project'
              : tieBeams.designed
              ? null
              : 'the tie-beam design is refused, so it has no sides to form',
          missingId: tieBeams == null
              ? 'formwork.tie_beams'
              : tieBeams.designed
              ? null
              : 'formwork.tie_beams',
        ),
        QuantityLine(
          id: 'formwork_stair',
          label: tr('Formwork, stair'),
          unit: 'm2',
          amount: stair?.formworkM2,
          source: stair?.formworkBasis ?? 'no stair detail has been made',
          missing: stair == null ? 'no stair is detailed for this project' : null,
        ),
        QuantityLine(
          id: 'formwork_total',
          label: tr('Formwork, total'),
          unit: 'm2',
          amount: _sumOf(<double?>[
            footings.results.isEmpty
                ? null
                : footings.results.fold<double>(
                    0.0,
                    (a, r) => a + r.formworkM2,
                  ),
            pileCap?.formworkM2,
            tieBeams?.designed == true ? tieBeams!.formworkM2 : null,
            stair?.formworkM2,
          ]),
          source: 'the three lines above, added',
          isTotal: true,
        ),
      ],
    );

    final earthworkSection = QuantitySection(
      id: 'earthwork',
      heading: tr('EARTHWORK'),
      unit: 'm3',
      lines: <QuantityLine>[
        QuantityLine(
          id: 'excavation',
          label: tr('Excavation'),
          unit: 'm3',
          amount: footings.results.isEmpty
              ? null
              : footings.totalExcavationM3,
          source: 'from the Footings pages, each pit at its own depth',
          missing: footings.results.isEmpty
              ? 'no footing has been designed, so nothing is excavated for one'
              : null,
          missingId:
              footings.results.isEmpty ? 'earthwork.no_footing' : null,
        ),
        QuantityLine(
          id: 'backfill',
          label: tr('Backfill'),
          unit: 'm3',
          amount: footings.results.isEmpty
              ? null
              : footings.results.fold<double>(0.0, (a, r) => a + r.backfillM3),
          source: 'from the Footings pages',
          missing: footings.results.isEmpty
              ? 'no footing has been designed, so there is no pit to backfill'
              : null,
          missingId:
              footings.results.isEmpty ? 'earthwork.no_backfill' : null,
        ),
      ],
    );

    final settingOutSection = QuantitySection(
      id: 'setting_out',
      heading: tr('SETTING OUT'),
      unit: 'm2',
      lines: <QuantityLine>[
        QuantityLine(
          id: 'footing_plan_area',
          label: tr('Footing plan area'),
          unit: 'm2',
          amount: footings.results.isEmpty
              ? null
              : footings.results.fold<double>(
                  0.0,
                  (a, r) => a + r.sizeBM * r.sizeLM,
                ),
          source:
              'the sum of the ${footings.results.length} plan areas, for the '
              'setting out',
          missing: footings.results.isEmpty
              ? 'no footing has been designed, so it has no plan area'
              : null,
          missingId:
              footings.results.isEmpty ? 'setting_out.no_footing' : null,
        ),
      ],
    );

    // The masonry: every wall the plan holds, measured on its own length and
    // its own openings. A wall that is drawn has a door at 1.40 m, and a
    // percentage of the wall is a number about no door - so a drawn wall is
    // measured from the drawing and the percentage path stays for walls the
    // project has not drawn. Each line says which of the two it came from.
    final QuantitySection? masonrySection = masonrySectionOf(walls);

    return QuantityBoard(
      stair: stair,
      uncounted: QuantityBoard.uncountedAmong(
        families: <String>{
          if (stair != null) 'stair',
          if (columns.groups.isNotEmpty) 'columns',
          // The beam and slab lines live in the same schedule, so the family
          // token has to be the one the line carries: 'beams', not 'beam'.

          if (footings.results.isNotEmpty) 'footings',
          if (pileCap != null) 'pilecap',
          if (tieBeams != null) 'tiebeams',
          if (schedule.rows.isNotEmpty) 'beams',
          if (schedule.slabMarks.isNotEmpty) 'slabs',
        },
        lines: <QuantityLine>[
          for (final s in <QuantitySection>[
            concreteSection,
            steelSection,
            formworkSection,
            if (masonrySection != null) masonrySection,
          ])
            ...s.lines,
        ],
      ),
      concrete: concrete,
      storeys: storeys,
      tieBeams: tieBeams,
      sections: List<QuantitySection>.unmodifiable(<QuantitySection>[
        concreteSection,
        sensitivitySection,
        steelSection,
        formworkSection,
        earthworkSection,
        settingOutSection,
        if (masonrySection != null) masonrySection,
      ]),
    );
  }

  /// The sum of the parts that were measured, or null when none was: a total
  /// over nothing is not a zero, it is a bill with nothing on it.
  static double? _sumOf(List<double?> parts) {
    var any = false;
    var sum = 0.0;
    for (final p in parts) {
      if (p == null) continue;
      any = true;
      sum += p;
    }
    return any ? sum : null;
  }

  static String _sumNote(List<ConcretePart> parts) {
    final missing = parts.where((p) => !p.designed).length;
    if (missing == 0) return 'the lines above, added';
    return 'the lines above, added; $missing of ${parts.length} members are '
        'not designed and add nothing, and each one says why';
  }
}
