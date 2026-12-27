// The dashboard's quantities, from one source each.
//
// The card used to take its steel total from the footings' design and its steel
// parts from the element schedules: one card, two sources, and the parts did not
// add up to the total it printed. The man prices work off that number.
//
// So the totals here are the sums of the parts, by construction: a total cannot
// disagree with the parts that are printed beside it, because it is them. The
// footings join the parts rather than standing behind the total on their own.
//
// And an element this card cannot compute is named, not dropped: a total that
// is short of an element he was not told about is worse than a number he knows
// is partial.

import '../bar_schedule.dart';
import '../footing_engine.dart';
import '../materials/steel_quantity.dart';

/// The dashboard's numbers, and what they are short of.
class DashboardQuantities {
  const DashboardQuantities({
    required this.steelKg,
    required this.concreteM3,
    required this.steelByElement,
    required this.concreteByElement,
    required this.uncomputed,
  });

  /// The sum of [steelByElement]. Equal to it by construction, never beside it.
  final double steelKg;

  /// The sum of [concreteByElement].
  final double concreteM3;

  /// Steel in kg, by the element's own kind: what the schedule's rows say,
  /// multiplied by how many elements that schedule stands for.
  final Map<String, double> steelByElement;

  /// Concrete in m3, by kind. Only the footings carry a concrete figure in the
  /// design today; the element schedules carry steel and formwork, not volume.
  final Map<String, double> concreteByElement;

  /// The kinds this card has no figure for, named so the card can say so. An
  /// empty list is every kind computed.
  final List<String> uncomputed;

  bool get isEmpty => steelKg <= 0 && concreteM3 <= 0;
}

/// The quantities, from the element schedules and the footing design.
DashboardQuantities dashboardQuantities({
  required List<ElementSchedule> elements,
  required List<FootingResult> footings,
  // The bill's own parts, when the caller has one. The laps, the anchored ends
  // and the waste are steel the site buys and the element rows do not carry, so
  // a card that prices the rows alone tells a man to buy less than the job
  // needs. They join the parts, so the total is still the parts beside it.
  SteelQuantity? bill,
}) {
  final steel = <String, double>{};
  for (final e in elements) {
    // One element's weight, once. `elements` is how many identical elements the
    // schedule stands for, and mergeIdentical has already multiplied every row
    // count by it, so multiplying here counted a merged group three or four
    // times over: the board's steel was 3.7 times the page's.
    final kg = e.totalKg;
    if (kg <= 0) continue;
    steel[e.kind] = (steel[e.kind] ?? 0) + kg;
  }
  // The bill's parts: laps, anchored ends, waste.
  if (bill != null) {
    void addPart(String name, double? kg) {
      if (kg == null || kg <= 0) return;
      steel[name] = (steel[name] ?? 0) + kg;
    }

    addPart('Laps', bill.lapsKg);
    addPart('Anchorage', bill.anchorageKg);
    addPart('Waste 8%', bill.wasteKg);
  }

  // The footings are elements of the building too. They used to be the whole
  // total on their own; here they are one part beside the others, which is what
  // they are. A footing schedule is an element like the rest, so when the
  // element list already carries its bars the design's own figure would count
  // the same steel a second time: the part is added only when nothing named it.
  final footingSteel = footings.fold<double>(0, (a, r) => a + r.kgTotal);
  if (footingSteel > 0 && !steel.containsKey('Footing')) {
    steel['Footing'] = (steel['Footing'] ?? 0) + footingSteel;
  }

  final concrete = <String, double>{};
  final footingConcrete = footings.fold<double>(0, (a, r) => a + r.concreteM3);
  if (footingConcrete > 0) concrete['Footing'] = footingConcrete;

  // Every kind the schedules name, with no concrete figure of its own: the
  // card says so instead of printing a total that quietly leaves them out.
  final uncomputed = <String>[
    for (final e in elements)
      if (!concrete.containsKey(e.kind)) e.kind,
  ].toSet().toList()..sort();

  var steelTotal = 0.0;
  for (final v in steel.values) {
    steelTotal += v;
  }
  var concreteTotal = 0.0;
  for (final v in concrete.values) {
    concreteTotal += v;
  }
  return DashboardQuantities(
    steelKg: steelTotal,
    concreteM3: concreteTotal,
    steelByElement: Map.unmodifiable(steel),
    concreteByElement: Map.unmodifiable(concrete),
    uncomputed: List.unmodifiable(uncomputed),
  );
}
