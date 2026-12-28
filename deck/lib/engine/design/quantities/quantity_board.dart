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
import 'package:astruct/l10n/l10n.dart';
import '../column/column_engine.dart';
import '../foundation/footing_engine.dart';
import '../foundation/pile_cap_engine.dart';
import '../foundation/tie_beam_engine.dart';
import '../model/building_model.dart';
import '../schedule/schedule_engine.dart';
import 'concrete_quantities.dart';
import '../stair/stair_takeoff.dart';
import 'member_inventory.dart';

/// One line of the bill.
class QuantityLine {
  const QuantityLine({
    required this.id,
    required this.label,
    required this.unit,
    required this.amount,
    required this.source,
    this.missing,
    this.isTotal = false,
    this.isComparison = false,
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

  /// True on the one line a section adds up to.
  final bool isTotal;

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
  List<QuantityLine> get parts =>
      lines.where((l) => !l.isTotal && !l.isComparison).toList(growable: false);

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
    this.stair,
    this.uncounted = const <String>[],
  });

  final ConcreteQuantities concrete;
  final List<QuantitySection> sections;

  /// How many storeys the one-storey figures were multiplied by.
  final int storeys;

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
  MemberInventory get inventory => memberInventoryOf(concrete);

  /// The concrete total, m3: the sum of the parts of the concrete section.
  ///
  /// This is the one concrete figure in the app. The materials takeoff and the
  /// cost card are given this number; neither re-derives one.
  double get concreteM3 => _section('concrete').partsSum;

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
    StairTakeoff? stair,
  }) {
    final storeys = model.floors;
    final concrete = ConcreteQuantities.of(
      model: model,
      columns: columns,
      footings: footings,
      pileCap: pileCap,
      tieBeams: tieBeams,
    );

    final footingSteel = footings.totalSteelKg;
    final columnSteel = columns.groups.fold<double>(
      0.0,
      (a, g) => a + g.steelKg,
    );
    final capSteel = pileCap == null
        ? null
        : pileCap.steelBottomKg + pileCap.steelTopKg;
    final beamSteel = schedule.steelKg * storeys;
    final slabSteel = schedule.slabSteelKg * storeys;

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
          ),
        QuantityLine(
          id: 'concrete_stair',
          label: tr('Concrete, stair'),
          unit: 'm3',
          amount: stair?.concreteM3,
          source: stair == null
              ? 'no stair detail has been made'
              : 'the waist on the slope, the steps and the half landing, from '
                    'the stair detail',
          missing: stair == null ? 'no stair is detailed for this project' : null,
        ),
        QuantityLine(
          id: 'concrete_total',
          label: tr('Concrete, total'),
          unit: 'm3',
          amount: concrete.totalM3 + (stair?.concreteM3 ?? 0),
          source: _sumNote(concrete.parts),
          isTotal: true,
        ),
      ],
    );

    final steelSection = QuantitySection(
      id: 'steel',
      heading: tr('REINFORCEMENT'),
      unit: 'kg',
      lines: <QuantityLine>[
        QuantityLine(
          id: 'steel_footings',
          label: tr('Footings'),
          unit: 'kg',
          amount: footings.results.isEmpty ? null : footingSteel,
          source: 'bars, dowels and mesh, summed from the Footings pages',
          missing: footings.results.isEmpty
              ? 'no footing has been designed, so no footing steel is counted'
              : null,
        ),
        QuantityLine(
          id: 'steel_columns',
          label: tr('Columns'),
          unit: 'kg',
          amount: columns.groups.isEmpty ? null : columnSteel,
          source: 'main steel and stirrups, summed from the Column pages',
          missing: columns.groups.isEmpty
              ? 'no column has been designed, so no column steel is counted'
              : null,
        ),
        QuantityLine(
          id: 'steel_pile_cap',
          label: tr('Pile cap'),
          unit: 'kg',
          amount: capSteel,
          source: pileCap == null
              ? 'not designed'
              : 'bottom ${pileCap.steelBottomKg.toStringAsFixed(1)} and top '
                    '${pileCap.steelTopKg.toStringAsFixed(1)}, from the Pile cap page',
          missing: pileCap == null
              ? 'the project has set no cap, so no cap steel is counted'
              : null,
        ),
        QuantityLine(
          id: 'steel_beams',
          label: tr('Beams'),
          unit: 'kg',
          amount: schedule.rows.isEmpty ? null : beamSteel,
          source:
              'the bar schedule is one storey: '
              '${schedule.steelKg.toStringAsFixed(1)} kg x $storeys storeys; '
              'the stirrups are outside that schedule',
          missing: schedule.rows.isEmpty
              ? 'no beam line has been designed, so the schedule has no rows'
              : null,
        ),
        QuantityLine(
          id: 'steel_slabs',
          label: tr('Slabs'),
          unit: 'kg',
          amount: schedule.slabMarks.isEmpty ? null : slabSteel,
          source:
              'the slab marks are one floor: '
              '${schedule.slabSteelKg.toStringAsFixed(1)} kg x $storeys floors',
          missing: schedule.slabMarks.isEmpty
              ? 'no slab panel has been designed, so no slab steel is counted'
              : null,
        ),
        QuantityLine(
          id: 'steel_tie_beams',
          label: tr('Tie beams'),
          unit: 'kg',
          amount: tieBeams?.designed == true ? tieBeams!.steelKg : null,
          source: tieBeams == null
              ? 'not designed'
              : 'the bars and links of ${tieBeams.count} ties over '
                    '${tieBeams.lengthM.toStringAsFixed(3)} m, designed on both '
                    'faces; the sheet\'s own estimate at '
                    '${tieBeams.config.sheetSteelRateKgM3.toStringAsFixed(0)} '
                    'kg/m3 would be '
                    '${tieBeams.sheetSteelKg.toStringAsFixed(1)} kg, and the two '
                    'are not the same number',
          missing: tieBeams == null
              ? 'no tie-beam design has run for this project'
              : tieBeams.designed
              ? null
              : 'the tie-beam design is refused: '
                    '${[...tieBeams.missing, ...tieBeams.refused.map((r) => r.$2)].join(', ')}',
        ),
        QuantityLine(
          id: 'steel_stair',
          label: tr('Steel, stair'),
          unit: 'kg',
          amount: stair?.steelKg,
          source: stair == null
              ? 'no stair detail has been made'
              : 'the ${stair.marks} marks of the stair, each cut length times '
                    'its count at d2/162.2',
          missing: stair == null ? 'no stair is detailed for this project' : null,
        ),
        QuantityLine(
          id: 'steel_total',
          label: tr('Steel, total'),
          unit: 'kg',
          amount: _sumOf(<double?>[
            footings.results.isEmpty ? null : footingSteel,
            columns.groups.isEmpty ? null : columnSteel,
            capSteel,
            schedule.rows.isEmpty ? null : beamSteel,
            schedule.slabMarks.isEmpty ? null : slabSteel,
            tieBeams?.designed == true ? tieBeams!.steelKg : null,
            stair?.steelKg,
          ]),
          source:
              'the lines above, added; laps are in no page of this set, and a '
              'line with no amount adds nothing',
          isTotal: true,
        ),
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
        ),
      ],
    );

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
          ])
            ...s.lines,
        ],
      ),
      concrete: concrete,
      storeys: storeys,
      sections: List<QuantitySection>.unmodifiable(<QuantitySection>[
        concreteSection,
        steelSection,
        formworkSection,
        earthworkSection,
        settingOutSection,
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
