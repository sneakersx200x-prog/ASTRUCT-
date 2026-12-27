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
import '../../input/materials/material_tables.dart';
import '../../input/text/l10n.dart';
import '../column/column_engine.dart';
import '../foundation/footing_engine.dart';
import '../foundation/pile_cap_engine.dart';
import '../model/building_model.dart';
import '../../input/project/project_inputs.dart';
import '../schedule/schedule_engine.dart';
import '../slab/slab_panels_for_model.dart';
import '../slab/slab_schedule.dart';
import '../slab/slab_two_way.dart';
import 'concrete_quantities.dart';
import 'concrete_rows.dart';
import 'member_inventory.dart';
import 'steel_quantities.dart';

/// Where a line's number comes from: a length and a section, or a coefficient
/// somebody chose.
///
/// The difference matters at the point of buying. A measured number can be
/// re-added from the drawing; a coefficient cannot, and a coefficient read as a
/// measurement is a number nobody can check going into a price.
enum QuantityBasis {
  /// Count x cut length x weight per metre, or area x thickness: re-addable.
  measured,

  /// A percentage or a ratio: the sheet's 8 % waste, the inner tie's 0.6.
  coefficient,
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
    this.isTotal = false,
    this.isComparison = false,
    this.basis = QuantityBasis.measured,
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

  /// True on a line printed beside a quantity and not part of the total: the
  /// same design weighed the way the workbook weighs it. A comparison that
  /// joined the total would double the bill.
  final bool isComparison;

  /// Whether the number was measured or allowed.
  final QuantityBasis basis;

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
    required this.inventory,
    required this.steel,
    required this.sections,
    required this.storeys,
  });

  final ConcreteQuantities concrete;

  /// What the building has, and what the model has of it: the members that are
  /// counted, the ones that are short, and the ones the model cannot represent.
  final MemberInventory inventory;

  /// The steel, member by member and item by item: main, stirrups, laps,
  /// anchorage and the allowance, each with its own number.
  final SteelQuantities steel;
  final List<QuantitySection> sections;

  /// How many storeys the one-storey figures were multiplied by.
  final int storeys;

  /// The concrete total, m3: the sum of the parts of the concrete section.
  ///
  /// This is the one concrete figure in the app. The materials takeoff and the
  /// cost card are given this number; neither re-derives one.
  double get concreteM3 => _section('concrete').partsSum;

  /// The reinforcement total, kg: the measured items plus the allowance, and
  /// the sum of the lines printed in its section.
  double get steelKg => steel.totalKg;

  double get steelTonnes => steelKg / 1000;

  /// Every number in the bill that is a coefficient rather than a measurement,
  /// in one place: what a reader is trusting when he prices the bill.
  ///
  /// A coefficient is not a mistake - the sheet has these two, and the bill
  /// applies them because the sheet does. But a coefficient read as a measured
  /// quantity is a number nobody can re-add, and this list is where it says so.
  List<String> get approximations => <String>[
    tpl(
      'the steel allowance: ${steel.wastePercent.toStringAsFixed(0)} % of the '
          'four measured items, Tables!C81 - the sheet\'s rate, applied to the '
          'weight and not to a cut plan',
      'هالك الحديد: ${steel.wastePercent.toStringAsFixed(0)}٪ من البنود الأربعة '
          'المقيسة، Tables!C81 — نسبة الشيت، مطبَّقة على الوزن لا على خطة قص',
      const [],
    ),
    tpl(
      'the inner ties: 0.6 of the outer tie\'s weight, the sheet\'s allowance, '
          'not a measured length',
      'الروابط الداخلية: ٠٫٦ من وزن الربطة الخارجية، تقدير الشيت، وليست طولاً '
          'مقيساً',
      const [],
    ),
  ];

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
  /// The bill of a building, built from the model and nothing else.
  ///
  /// One call, so a screen does not have to know the order the designs run in:
  /// the columns, the footings, the beam schedule and the slab panels are made
  /// here and handed to [of]. A screen that built them itself would be a second
  /// place that decides which design feeds the bill, and the day one of them
  /// changed the two would disagree about the same building.
  ///
  /// Nothing is assumed: the grades, the bearing pressure, the founding depth
  /// and the service ratio come from the project the model was built from. A
  /// project that has not entered one of them gets a design that says so, not a
  /// default, and the bill prints the gap.
  static QuantityBoard forModel(
    BuildingModel model, {
    ColumnsConfig? columnsConfig,
    FootingsConfig? footingsConfig,
    PileCapDesign? pileCap,
  }) {
    final inputs = model.inputs;
    final columns = modelColumnDesign(
      model,
      columnsConfig ??
          ColumnsConfig(
            fcu: inputs.number('slab', 'fcu', 0),
            fy: inputs.number('slab', 'fy', 0),
            nFloors: model.floors,
          ),
    );
    final footings = footingsForModel(
      model,
      config:
          footingsConfig ??
          FootingsConfig(
            // Null when the project has not entered them: a bearing pressure
            // from an indicative table is a footing for another building.
            qAllow: _entered(inputs, 'foundation', 'qAllow'),
            foundingDepth: _entered(inputs, 'foundation', 'foundingDepth'),
            fcu: inputs.number('slab', 'fcu', 0),
            fy: inputs.number('slab', 'fy', 0),
            serviceRatio: _entered(inputs, 'foundation', 'serviceRatio'),
          ),
    );
    final panels = slabPanelsForModel(model);
    return of(
      model: model,
      columns: columns,
      footings: footings,
      schedule: scheduleForModel(model),
      pileCap: pileCap,
      panels: panels.panels.map((p) => p.forSchedule).toList(),
    );
  }

  static QuantityBoard of({
    required BuildingModel model,
    required ColumnsDesign columns,
    required FootingsDesign footings,
    required BarSchedule schedule,
    PileCapDesign? pileCap,
    List<({String id, TwoWayDesign design})> panels =
        const <({String id, TwoWayDesign design})>[],
  }) {
    final storeys = model.floors;
    // The slab marks are the panels' own bars. When a caller has designed the
    // panels they are added to the one schedule here, so a slab is counted once
    // and its steel joins the same rows the beams do.
    final bars = panels.isEmpty ? schedule : scheduleWithPanels(schedule, panels);
    // The sections the design produced, carried into the model before anything
    // is measured: the model was built before the design ran, so reading it as
    // it was built would measure the inputs he typed instead of the beams that
    // were designed.
    final designed = model.withDesign();
    final concrete = ConcreteQuantities.of(
      model: designed,
      columns: columns,
      footings: footings,
      pileCap: pileCap,
    );


    final inventory = memberInventoryOf(concrete);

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
          id: 'concrete_total',
          label: tr('Concrete, total'),
          unit: 'm3',
          amount: concrete.totalM3,
          source: '${_sumNote(concrete.parts)}. ${inventory.summary}',
          isTotal: true,
        ),
        // The two measures of the same concrete, side by side, and the whole of
        // their difference named member by member. Neither joins the total: the
        // bill's number is the sum of the parts above, and a comparison that
        // could be added to it would be a second answer.
        QuantityLine(
          id: 'concrete_sheet_method',
          label: tr('Concrete, the sheet\'s method'),
          unit: 'm3',
          amount: concreteSheetMethodM3(designed, concrete),
          source: concreteSheetMethodNote(designed, concrete),
          isComparison: true,
        ),
        QuantityLine(
          id: 'concrete_by_calculation',
          label: tr('Concrete, by the calculation'),
          unit: 'm3',
          amount: concrete.totalM3,
          source: concreteDifferenceNote(designed, concrete),
          isComparison: true,
        ),
      ],
    );

    // The what-if the comparison line needs: the same panels at the sheet's own
    // thickness, cut the bill's way. It is a second design on purpose, and it is
    // never added to the bill - it exists so the difference between the two
    // measures can be split into the method and the thickness.
    double? executionAtSheetThickness;
    double? sheetMethodAtSheetThickness;
    if (panels.isNotEmpty) {
      final atSheet = slabPanelsForModel(
        model,
        thicknessOverrideMm: kSheetSlabThicknessMm,
      );
      var kg = 0.0;
      for (final panel in atSheet.panels) {
        for (final r in slabBarSchedule(panel.design)) {
          kg += r.weightKg;
        }
      }
      executionAtSheetThickness = kg * storeys;
      var formulaKg = 0.0;
      for (final panel in atSheet.panels) {
        final d = panel.design;
        formulaKg +=
            (d.asPosShort +
                d.asPosLong +
                0.4 * (d.asNegShort + d.asNegLong)) *
            0.00785 *
            d.shortSpan *
            d.longSpan;
      }
      sheetMethodAtSheetThickness = formulaKg * storeys;
    }

    final steel = SteelQuantities.of(
      model: model,
      columns: columns,
      footings: footings,
      schedule: bars,
      pileCap: pileCap,
      storeys: storeys,
      panels: panels,
      executionAtSheetThicknessKg: executionAtSheetThickness,
      sheetMethodAtSheetThicknessKg: sheetMethodAtSheetThickness,
      // The grade the laps are measured against. Absent is not an error here:
      // the tension lap of cl 4-2-5-4-1 does not read it.
      fy: model.inputs.number('slab', 'fy', 0),
    );

    final steelSection = QuantitySection(
      id: 'steel',
      heading: tr('REINFORCEMENT'),
      unit: 'kg',
      lines: <QuantityLine>[
        for (final item in SteelItem.values)
          QuantityLine(
            id: 'steel_${item.name}',
            label: item.label,
            unit: 'kg',
            amount: steel.rows.isEmpty ? null : steel.kgOf(item),
            source: _steelSource(item, steel),
            missing: steel.rows.isEmpty
                ? 'nothing has been designed yet, so there is no steel to count'
                : null,
            // The allowance is a percentage of the four measured items, not a
            // measured weight: it is marked so nobody prices it as a quantity.
            basis: item == SteelItem.waste
                ? QuantityBasis.coefficient
                : QuantityBasis.measured,
          ),
        for (final c in steel.sheetMethod) ...<QuantityLine>[
          QuantityLine(
            id: 'steel_${c.element.toLowerCase()}_execution',
            label: tr('{0}, execution').replaceFirst('{0}', tr(c.element)),
            unit: 'kg',
            amount: c.executionKg,
            source: _executionNote(c),
            isComparison: true,
          ),
          QuantityLine(
            id: 'steel_${c.element.toLowerCase()}_sheet_method',
            label: tr("{0}, the sheet's method").replaceFirst('{0}', tr(c.element)),
            unit: 'kg',
            amount: c.sheetMethodKg,
            source: _comparisonNote(c),
            isComparison: true,
          ),
        ],
        // A family the engine does not design at all, printed so its absence is
        // a line with a reason rather than a hole in the total.
        QuantityLine(
          id: 'steel_tie_beams',
          label: tr('Tie beams'),
          unit: 'kg',
          amount: null,
          source: 'not designed',
          // A sentence the screen prints, so it is written in both languages
          // here rather than left to arrive in English inside an Arabic bill.
          missing: tpl(
            'the engine designs no tie beam: the model has no such family, so '
                'no steel is counted for one. The sheet carries 622.50 kg for '
                'its tie beams, and that is the whole of this line',
            'المحرك لا يصمّم كمرات ربط: الموديل لا يحمل هذه العائلة، فلا حديد '
                'يُحسب لها. والشيت فيه 622.50 كجم لكمرات الربط، وهذا هو كل هذا '
                'السطر',
            const [],
          ),
        ),
        for (final gap in steel.missing)
          QuantityLine(
            id: 'steel_missing_${gap.element.toLowerCase()}',
            label: tr(gap.element),
            unit: 'kg',
            amount: null,
            source: 'not measured',
            missing: gap.reason,
          ),
        QuantityLine(
          id: 'steel_total',
          label: tr('Steel, total'),
          unit: 'kg',
          amount: steel.rows.isEmpty ? null : steel.totalKg,
          source:
              'the measured items above, plus the ${steel.wastePercent.toStringAsFixed(0)} % '
              'allowance; a family with no amount adds nothing and says why',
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
          ]),
          source: 'the two lines above, added',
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
      concrete: concrete,
      inventory: inventory,
      steel: steel,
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

  /// What the two measures disagree by, and how much of it is the method and
  /// how much is the slab being thinner than the sheet's.
  /// The execution half of the pair, said plainly: it is a part of the main
  /// line above, not an addition to it. A reader who adds the two gets a
  /// number that is neither the bill nor the design.
  static String _executionNote(SheetMethodLine c) => tpl(
    'the same panels cut the bill\'s way, weighed on their own: this number is '
        'already inside the main line above, so it is not added to it. It is '
        'here so the sheet\'s own measure can be read beside it',
    'نفس البلاطات مقصوصة بطريقة الحصر وموزونة لوحدها: الرقم ده داخل في بند '
        'الحديد الرئيسي فوق، فمش بيتجمع عليه. مكانه هنا عشان مقياس الشيت يتقرا '
        'جنبه',
    const [],
  );

  static String _comparisonNote(SheetMethodLine c) {
    final method = c.methodDifferenceKg;
    final thickness = c.thicknessDifferenceKg;
    final whole = c.sheetDifferenceKg;
    final splitEn = thickness == null || whole == null
        ? ''
        : ' Against the sheet\'s formula at the sheet\'s own thickness the '
              'difference is ${whole.toStringAsFixed(1)} kg, and it splits in '
              'two without a remainder: ${method.toStringAsFixed(1)} kg is the '
              'length rule and ${thickness.toStringAsFixed(1)} kg is the slab '
              'being thinner than the sheet\'s '
              '${kSheetSlabThicknessMm.toStringAsFixed(0)} mm (the clause gives '
              '130 where the sheet took 140).';
    final splitAr = thickness == null || whole == null
        ? ''
        : ' وبمقياس الشيت على سمك الشيت نفسه الفرق '
              '${whole.toStringAsFixed(1)} كجم، وينقسم نصين من غير باقي: '
              '${method.toStringAsFixed(1)} كجم فرق طريقة الطول، و'
              '${thickness.toStringAsFixed(1)} كجم لأن البلاطة أرق من '
              '${kSheetSlabThicknessMm.toStringAsFixed(0)} مم بتاعة الشيت (البند '
              'يعطي 130 والشيت أخذ 140).';
    return tpl(
      'the same design by the sheet\'s formula at this thickness; execution is '
          '${c.ratio.toStringAsFixed(2)} x this line, a difference of '
          '${c.differenceKg.toStringAsFixed(1)} kg.$splitEn',
      'نفس التصميم بمعادلة الشيت على السمك ده؛ التنفيذ '
          '${c.ratio.toStringAsFixed(2)} × السطر ده، بفرق '
          '${c.differenceKg.toStringAsFixed(1)} كجم.$splitAr',
      const [],
    );
  }


  /// Where one item of the steel comes from, in words. Each sentence names the
  /// design that produced the number, because the bill's rule is that a figure
  /// can be walked back to the member it came from.
  static String _steelSource(SteelItem item, SteelQuantities steel) {
    return switch (item) {
      // Generated from the rows the number is the sum of: a sentence written
      // by hand beside a number goes stale the day the number changes, and a
      // stale sentence is worse than none - it lends the number a confidence
      // nothing checked.
      SteelItem.main => _mainSource(steel),
      SteelItem.stirrups => _itemSource(steel, SteelItem.stirrups),
      SteelItem.laps => _itemSource(steel, SteelItem.laps),
      SteelItem.anchorage => _itemSource(steel, SteelItem.anchorage),
      SteelItem.waste => _itemSource(steel, SteelItem.waste),
    };
  }

  static String _sumNote(List<ConcretePart> parts) {
    final missing = parts.where((p) => !p.designed).toList();
    if (missing.isEmpty) {
      return tpl(
        'the lines above, added; every member the building has is counted',
        'السطور فوق، مجموعة؛ وكل عنصر في المبنى محسوب',
        const [],
      );
    }
    // An incomplete total that reads as a total is worse than a stop: a number
    // with a hole in it goes into a priced bill, and nothing on the page says
    // the hole is there. So the sentence starts with the hole and names what
    // is missing from it.
    final names = missing.map((p) => p.label).join('، ');
    return tpl(
      'INCOMPLETE: ${missing.length} of ${parts.length} members are not '
          'counted, so this total is short by them - $names',
      'الإجمالي ناقص: ${missing.length} من ${parts.length} عنصراً غير محسوب، '
          'فالمجموع أقل منها — $names',
      const [],
    );
  }
}

/// The concrete the way the sheet measures it: the slab at its full area and
/// every beam at its whole depth, so the strip of slab over each beam is
/// counted in the slab and again in the beam. Everything else is the design's
/// own number, which is why the two measures differ only in the beams.
double concreteSheetMethodM3(BuildingModel model, ConcreteQuantities concrete) {
  final beams = concrete.byId('beams');
  if (beams == null || !beams.designed) return concrete.totalM3;
  final full = rowsSum(
    beamRows(model, model.beamDepthPerLine, fullSection: true),
  );
  return concrete.totalM3 - beams.counted + full;
}

/// What the sheet's measure does, in the line's own words.
String concreteSheetMethodNote(BuildingModel model, ConcreteQuantities concrete) {
  final beams = concrete.byId('beams');
  if (beams == null || !beams.designed) {
    return 'the beams are not measured here, so this is the same number as the '
        'calculation';
  }
  final full = rowsSum(
    beamRows(model, model.beamDepthPerLine, fullSection: true),
  );
  return tpl(
    'the slab at its full area and every beam at its whole depth, so the strip '
        'of slab over each beam is counted in the slab and again in the beam: '
        'the beams are ${full.toStringAsFixed(3)} m3 this way against '
        '${beams.counted.toStringAsFixed(3)} m3 measured below the slab. The '
        'columns, the footings and the blinding are their own designs in both',
    'البلاطة بمساحتها كاملة وكل كمرة بعمقها كله، فيُعدّ شريط البلاطة فوق كل '
        'كمرة في البلاطة ومرة أخرى في الكمرة: الكمرات ${full.toStringAsFixed(3)} '
        'م3 بهذه الطريقة مقابل ${beams.counted.toStringAsFixed(3)} م3 محسوبة '
        'تحت البلاطة. والأعمدة والقواعد والنظافة بأرقام تصاميمها في الطريقتين',
    const [],
  );
}

/// The difference between the two measures, member by member, and which one is
/// right.
String concreteDifferenceNote(
  BuildingModel model,
  ConcreteQuantities concrete,
) {
  final beams = concrete.byId('beams');
  if (beams == null || !beams.designed) {
    return 'the beams are not measured, so there is no difference to name';
  }
  final full = rowsSum(
    beamRows(model, model.beamDepthPerLine, fullSection: true),
  );
  final diff = full - beams.counted;
  final same = concrete.parts
      .where((p) => p.id != 'beams')
      .map((p) => p.label)
      .join(', ');
  return tpl(
    'the beams\' depth below the slab, so the strip over each beam is counted '
        'once. The whole difference of ${diff.toStringAsFixed(3)} m3 is that '
        'strip and it belongs to one member: the beams are '
        '${beams.counted.toStringAsFixed(3)} m3 measured below the slab and '
        '${full.toStringAsFixed(3)} m3 at their whole depth. $same are the same '
        'number in both, so they add nothing to the difference. The measure '
        'below the slab is the right one: the slab already holds the strip, and '
        'the sheet\'s method counts it twice. The comparison is on the default '
        'model; the sheet\'s own building is not connected yet',
    'عمق الكمرات تحت البلاطة، فيُعدّ الشريط فوق كل كمرة مرة واحدة. والفرق كله '
        '${diff.toStringAsFixed(3)} م3 هو هذا الشريط ويخصّ عضواً واحداً: الكمرات '
        '${beams.counted.toStringAsFixed(3)} م3 محسوبة تحت البلاطة و'
        '${full.toStringAsFixed(3)} م3 بعمقها كله. و$same أرقامها واحدة في '
        'الطريقتين فلا تضيف شيئاً للفرق. والمقياس تحت البلاطة هو الصح: البلاطة '
        'تحمل الشريط أصلاً، وطريقة الشيت تعدّه مرتين. والمقارنة على الموديل '
        'الافتراضي، ومبنى الشيت نفسه لسه محتاج توصيل',
    const [],
  );
}

/// What the main steel is made of, read off the rows it is the sum of.
String _mainSource(SteelQuantities steel) {
  final families = steel.byElement;
  if (families.isEmpty) return 'no member has been designed';
  final parts = families
      .map((f) => '${f.element} ${f.mainKg.toStringAsFixed(1)} kg')
      .join(' · ');
  return "the bars each member's own design cut, added up by family: $parts";
}

/// One item of the steel, read off the families that carry it: the same rows
/// the number is the sum of, so the sentence cannot describe a different bill.
String _itemSource(SteelQuantities steel, SteelItem item) {
  final families = steel.byElement.where((f) => f.kgOf(item) > 0).toList();
  if (families.isEmpty) return 'no member carries this item';
  final parts = families
      .map((f) => '${f.element} ${f.kgOf(item).toStringAsFixed(1)} kg')
      .join(' · ');
  final head = switch (item) {
    SteelItem.main => "the bars each member's own design cut",
    SteelItem.stirrups => 'the links each member built',
    SteelItem.laps => 'the splices and the bars longer than the '
        '${barStockLengthM.toStringAsFixed(0)} m stock (1.3 Ld, cl 4-2-5-4-1)',
    SteelItem.anchorage =>
      'Ld + 0.30 d at each end that stops (cl 4-2-5-3-a), and the dowels',
    SteelItem.waste =>
      '${steel.wastePercent.toStringAsFixed(0)} % of the four measured items, '
          'Tables!C81',
  };
  return '$head, added up by family: $parts';
}

/// A number the project holds, or null when it holds none.
double? _entered(ProjectInputs inputs, String module, String key) {
  final v = inputs.project?.modules[module]?[key];
  return v is num ? v.toDouble() : null;
}
