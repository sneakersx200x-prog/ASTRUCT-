// The stair as data: the schedule a bender works from, the quantities a bill
// carries, and the check that the two agree with the plates.
//
// Nothing here draws and nothing here knows what paper is. The plates were
// drawn by a layout engine that is being replaced; the numbers under them are
// not, and a schedule trapped inside a drawing function dies with the drawing.
// So the marks, their cut lengths, their weights, the concrete and the formwork
// are read here, once, and any engine - the old one, the new one, a spreadsheet
// - prints what this returns.
import 'dart:math' as math;

import 'stair_detailing.dart';

/// One row of the bar schedule: what a bender is handed.
class BarScheduleRow {
  const BarScheduleRow({
    required this.mark,
    required this.role,
    required this.diameterMm,
    required this.count,
    required this.cutLengthMm,
    required this.shape,
    required this.bends,
    required this.totalLengthM,
    required this.weightKg,
    required this.source,
  });

  final String mark;
  final String role;
  final double diameterMm;
  final int count;
  final double cutLengthMm;
  final String shape;

  /// How many bends the bar takes. -1 means the shape is not in the table
  /// below, which is a row to look at rather than a zero to print.
  final int bends;

  final double totalLengthM;
  final double weightKg;

  /// Where the number comes from: the clause, the page, or the word that says
  /// it is practice and not a clause.
  final String source;
}

/// The bends a shape takes, by the name the engine gives it.
///
/// A straight bar is not bent; a distribution bar is not bent; a nosing bar
/// turns down at each end, so two; one crank is one kink, two bends; two cranks
/// is two kinks, four. A shape this table does not carry comes back as -1 and
/// the schedule prints it as unknown: a bend count is what a bender sets the
/// machine by, and a guess there is a bent bar in the wrong place.
int bendsForShape(String shape) => switch (shape) {
  'straight' => 0,
  'distribution' => 0,
  'nosing' => 2,
  'one crank' => 2,
  'two cranks' => 4,
  _ => -1,
};

/// The weight of a bar, kg: the same d^2/162.2 the engine and the app use.
double barWeightKg(double diameterMm, double lengthM) =>
    lengthM * diameterMm * diameterMm / 162.2;

/// The schedule for one stair, one row per mark, in the order the engine made
/// them.
List<BarScheduleRow> stairBarSchedule(StairDetail detail) => [
  for (final m in detail.marks)
    BarScheduleRow(
      mark: m.mark,
      role: m.role,
      diameterMm: m.diameterMm,
      count: m.count,
      cutLengthMm: m.cutLengthMm,
      shape: m.shape,
      bends: bendsForShape(m.shape),
      totalLengthM: m.count * m.cutLengthMm / 1000,
      weightKg: barWeightKg(
        m.diameterMm,
        m.count * m.cutLengthMm / 1000,
      ),
      source: m.source,
    ),
];

/// What one stair takes, split the way a bill splits it.
class StairTakeoff {
  const StairTakeoff({
    required this.concreteM3,
    required this.concreteParts,
    required this.steelKg,
    required this.formworkM2,
    required this.formworkBasis,
    required this.marks,
  });

  final double concreteM3;

  /// The concrete by part, in the order the bill reads it: the waist on the
  /// slope, the steps, and the half landing, each over both flights. The parts
  /// are what the total is: [concreteM3] is their sum, not a separate number.
  final List<({String part, double m3})> concreteParts;

  final double steelKg;
  final double formworkM2;

  /// The formula the formwork came from, in words, because there is no clause
  /// behind it: the underside of the flight and the face of every riser are
  /// formed, the landing's edges are not counted here.
  final String formworkBasis;

  final int marks;

  double get steelKgPerM3 => concreteM3 == 0 ? 0 : steelKg / concreteM3;
}

/// The stair's quantities, from the stair's own geometry and marks.
///
/// The concrete was computed inside the drawing that printed it, so a plate
/// that was redrawn took the bill with it. It is here instead.
StairTakeoff stairTakeoff({
  required StairDetail detail,
  required double runMm,
  required double slopeDeg,
  required double widthMm,
  required double waistMm,
  required double riserMm,
  required double treadMm,
  required int goingsPerFlight,
  required double landingMm,
  required double overallWidthMm,
}) {
  final theta = slopeDeg * math.pi / 180;
  final inclined = runMm / math.cos(theta) / 1000;
  final flightWaist = inclined * (widthMm / 1000) * (waistMm / 1000);
  final steps =
      goingsPerFlight * (0.5 * (riserMm / 1000) * (treadMm / 1000) * (widthMm / 1000));
  final landing =
      (landingMm / 1000) * (overallWidthMm / 1000) * (waistMm / 1000);
  // The parts are the decomposition, and the total is their sum - not a second
  // number that the parts are then compared against. A list that carried both
  // a flight and the flight's own waist and steps counted the concrete twice,
  // and the bill showed a difference of a whole flight beside a total that was
  // right. Each part below is both flights' worth, so the three add to the
  // total by construction.
  final concreteParts = <({String part, double m3})>[
    (part: 'waist on the slope, two flights', m3: 2 * flightWaist),
    (part: 'steps, two flights', m3: 2 * steps),
    (part: 'half landing', m3: landing),
  ];
  final concrete = concreteParts.fold<double>(0, (a, p) => a + p.m3);

  final rows = stairBarSchedule(detail);
  final steel = rows.fold<double>(0, (a, r) => a + r.weightKg);

  // Formed: the inclined soffit of both flights, and the face of every riser.
  // A stair's steps are cast against the flight above or against the form, and
  // the riser face is the part that is always formed. No clause sets this
  // formula; it is stated here so the number can be argued with.
  final soffit = 2 * inclined * (widthMm / 1000);
  final riserFaces =
      2 * goingsPerFlight * (riserMm / 1000) * (widthMm / 1000);
  final formwork = soffit + riserFaces;

  return StairTakeoff(
    concreteM3: concrete,
    concreteParts: concreteParts,
    steelKg: steel,
    formworkM2: formwork,
    formworkBasis:
        'inclined soffit of both flights plus the face of every riser; the '
        'landing edges are not counted. No clause: stated here to be argued '
        'with.',
    marks: rows.length,
  );
}

/// The two directions a mark can fail: on a plate and not in the schedule, or
/// in the schedule and on no plate.
///
/// The plates carry their own labels, and a plate that names a bar the schedule
/// does not is a bar a bender cannot cut: he reads L1 on the drawing and finds
/// no L1 in the table. The check is a set comparison and nothing else, so it
/// cannot be talked round.
({List<String> onPlateNotScheduled, List<String> scheduledNotOnPlate})
    stairMarkCheck({
  required StairDetail detail,
  required Set<String> marksOnPlates,
}) {
  final scheduled = detail.marks.map((m) => m.mark).toSet();
  final a = marksOnPlates.difference(scheduled).toList()..sort();
  final b = scheduled.difference(marksOnPlates).toList()..sort();
  return (onPlateNotScheduled: a, scheduledNotOnPlate: b);
}

/// A lap length, and the rule it came from.
class StairLap {
  const StairLap({
    required this.lapMm,
    required this.bondMm,
    required this.multiplier,
    required this.basis,
  });

  /// The lap a bender makes.
  final double lapMm;

  /// The bond length the table prints for this diameter: 400 for T8, 600 for
  /// T12 at fcu 30 with ribbed bars.
  final double bondMm;

  /// 1.0 or 1.3, and why.
  final double multiplier;

  /// The clause, the page and the two conditions, in words.
  final String basis;
}

/// The bond length the table prints, by diameter, at fcu = 30 with ribbed bars.
///
/// Read from item 4-2-5-4, printed pages 4-57 to 4-59, and from table (4-9) on [[tag:page-from-register:4-57]]
/// printed 4-53. A diameter the table was not read for comes back null: a bond
/// length for T16 is not this file's to guess.
double? stairBondLengthMm(double diameterMm) => switch (diameterMm) {
  8 => 400,
  12 => 600,
  _ => null,
};

/// The lap for one bar, with both conditions of the clause applied.
///
/// The clause raises the lap to 1.3 x the bond length when the section carries
/// more than half its bars spliced at one place, OR when the steel provided is
/// less than twice what the section needs. The two conditions are separate and
/// either one raises it; reading them as one is how a lap comes out short.
///
/// eta is 1.0 here and that is a decision, not a default: the 1.30 of the
/// clause applies when the concrete cast under the bar is deeper than 300 mm,
/// and a stair's waist is 100 to 160 mm, so the condition is not met.
///
/// The floor of 40 phi or 300 mm, whichever is greater, is item ج on printed
/// 4-51. A lap in axial tension is not allowed at all by the same item; a stair
/// has none, and a caller that says it has one is refused rather than given a
/// number.
StairLap? stairLapFor({
  required double diameterMm,
  required double asProvidedMm2,
  required double asRequiredMm2,
  required double splicedShare,
  required bool axialTension,
  required double concreteUnderBarMm,
}) {
  final bond = stairBondLengthMm(diameterMm);
  if (bond == null) return null;
  if (axialTension) return null;
  final double eta = concreteUnderBarMm > 300 ? 1.30 : 1.00;
  final bool steelThin =
      asRequiredMm2 > 0 && asProvidedMm2 < 2 * asRequiredMm2;
  final bool manySpliced = splicedShare > 0.5;
  final double multiplier = (steelThin || manySpliced) ? 1.3 : 1.0;
  final double floor = math.max(40 * diameterMm, 300);
  final double lap = math.max(bond * multiplier, floor);
  final reasons = <String>[
    if (steelThin)
      'the steel provided is less than twice the steel required '
          '(${asProvidedMm2.toStringAsFixed(0)} against '
          '${asRequiredMm2.toStringAsFixed(0)} mm2/m)',
    if (manySpliced)
      'more than half the bars are spliced at one place '
          '(${(splicedShare * 100).toStringAsFixed(0)} per cent)',
  ];
  return StairLap(
    lapMm: lap,
    bondMm: bond,
    multiplier: multiplier,
    basis:
        'bond length ${bond.toStringAsFixed(0)} mm for T${diameterMm.toStringAsFixed(0)} '
        'at fcu 30, item 4-2-5-4 printed 4-57 to 4-59 and table (4-9) on '
        'printed 4-53; multiplier ${multiplier.toStringAsFixed(1)} because '
        '${reasons.isEmpty ? "neither condition of the clause is met, so the "
              "lap is the bond length itself" : reasons.join(", and ")}; '
        'eta = ${eta.toStringAsFixed(2)} because the concrete under the bar is '
        '${concreteUnderBarMm.toStringAsFixed(0)} mm, and the 1.30 of the '
        'clause needs more than 300 mm; the floor of 40 phi or 300 mm, '
        'whichever is greater, is item ج on printed 4-51.',
  ); // [[tag:page-from-register:4-57]]
}

/// The lap the stair's main bar takes, read off the detail.
///
/// The note on the plate used to say "Lap length: not entered, because the
/// clause that sets it has not been read yet". The clause has been read now, so
/// the note prints a number with its source, or the reason it has none.
({StairLap? lap, String? missing}) stairLapForDetail(
  StairDetail detail, {
  required double concreteUnderBarMm,
  double splicedShare = 0,
}) {
  final main = detail.marks.firstWhere(
    (m) => m.position == 'bottom' && m.role.contains('main'),
    orElse: () => detail.marks.first,
  );
  final design = detail.flights.isEmpty ? null : detail.flights.first.design;
  if (design == null) {
    return (lap: null, missing: 'the flight has no design to take a lap from');
  }
  final lap = stairLapFor(
    diameterMm: main.diameterMm,
    asProvidedMm2: main.areaPerMetre,
    asRequiredMm2: design.asRequired,
    splicedShare: splicedShare,
    axialTension: false,
    concreteUnderBarMm: concreteUnderBarMm,
  );
  return (
    lap: lap,
    missing: lap == null
        ? 'the bond length for T${main.diameterMm.toStringAsFixed(0)} has not '
              'been read from the table'
        : null,
  );
}
