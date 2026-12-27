// The steel a bill carries, not the bars a design counts.
//
// The schedule's total is the designed bars: the rows it prints, each at its
// cut length. That is the right number for a bar list and the wrong number for
// a price, because a building also buys the laps, the anchorage at every
// terminating bar, and the waste on the site. The sheet's own bill is 22.43 t on
// this building (its BOQ cell E32, `SUM(stl_gross)`), and that is its net
// 20,766.60 kg (D32, `SUM(stl_net)`) with its own 8 % waste on every row (E20 to
// E31 are `D*(1+bq_misc/100)*(1+st_waste/100)`, and st_waste is 8 % in
// Tables!C81). So the sheet's own waste is in its gross figure, and a comparison
// of the app's net against 22.43 t would count 8 % twice.
//
// What the sheet's slabs are: 8,649.14 kg net (BOQ D20, `SUMPRODUCT(sl_mass,
// sl_apan)*n_floors`). Its mass per square metre, Slabs!AU, is
// `((BH+BJ) + 0.4*(BI+BK)) * 0.00785` - the two bottom directions at full length
// and the two top directions at 0.4 of the span - so the sheet carries a
// designed mesh, not a full mesh top and bottom. The app's panel rows have the
// same shape (bottom both ways at the span, top strips at the two supports at
// L/4 + 0.15). The two are the same kind of quantity, and the difference between
// them is a length and a storey count, not a method.
//
// So this file splits the total into the parts and says, for each, what it is
// computed from. A part that cannot be computed from what the tree holds is
// absent with the reason written down - never a percentage of a guess. A
// quantity that becomes money is the last place to invent a number.

import '../bar_schedule.dart';
import '../development_length.dart';

/// One part of the bill: a name, a weight, and the basis it was computed on.
class SteelPart {
  const SteelPart({
    required this.name,
    required this.kg,
    required this.basis,
    this.computed = true,
  });

  /// designed, laps, anchorage, waste.
  final String name;

  /// Kilograms. Null when the part is not computed, and [basis] then says why.
  final double? kg;

  /// Where the number comes from, or why there is none.
  final String basis;

  final bool computed;
}

/// The bill's four parts and the total of the parts that have a number.
class SteelQuantity {
  const SteelQuantity({required this.parts});

  final List<SteelPart> parts;

  SteelPart part(String name) => parts.firstWhere((p) => p.name == name);

  double? get designedKg => part('designed').kg;
  double? get lapsKg => part('laps').kg;
  double? get anchorageKg => part('anchorage').kg;
  double? get wasteKg => part('waste').kg;

  /// The total of what is computed. It is not called the bill's total while a
  /// part is missing: a total that silently leaves out the laps is the shortfall
  /// this file exists to end.
  double get computedKg => parts.fold(0.0, (sum, p) => sum + (p.kg ?? 0));

  /// The parts still missing, in words.
  List<SteelPart> get missing => parts.where((p) => !p.computed).toList();

  /// The bill for a project's own element schedules: the lap and the waste this
  /// app states, and the grades the project holds, so Ld is resolved per bar.
  ///
  /// One construction, called by the schedule page and by the dashboard. A
  /// second copy of these inputs is how a page and a card come to print two
  /// different bills for one building.
  static SteelQuantity forProject({
    required List<ElementSchedule> schedules,
    required double? fcu,
    required double? fy,
    double lapMm = 800,
    double wastePercent = 8,
  }) {
    final f = fcu;
    final y = fy;
    return SteelQuantity.of(
      schedules: schedules,
      ldMm: null,
      lapMm: lapMm,
      ldMmFor: f == null || y == null
          ? null
          : (d) => developmentLengthMm(
              phiMm: d,
              fy: y,
              fcu: f,
              surface: BarSurface.deformed,
            ),
      wastePercent: wastePercent,
    );
  }

  /// The bill for one set of element schedules.
  ///
  /// [lapMm] is the lap the project's rule gives: the sheet's beam cell FM8 is
  /// a hand-typed 800 mm, and its column lap is 1.3 Ld per bar (Bars!F48), which
  /// on the sheet's inputs is 1040 mm. The engine's own Ld is [ldMm]. [wastePercent] is the allowance on top - the app's own input
  /// is 8 %, stated as practice and not as a code value.
  static SteelQuantity of({
    required List<ElementSchedule> schedules,
    required double? ldMm,
    required double? lapMm,
    required double wastePercent,
    // Ld moves with the bar's diameter, so a bill that carries more than one
    // diameter cannot use a single number without misstating some of its rows.
    // When the caller can resolve it per bar, it does.
    double? Function(double diameterMm)? ldMmFor,
  }) {
    final byKind = <String, double>{};
    for (final e in schedules) {
      final kg = e.totalKg;
      if (kg <= 0) continue;
      byKind[e.kind] = (byKind[e.kind] ?? 0) + kg;
    }
    final designed = byKind.values.fold(0.0, (a, b) => a + b);

    // Laps and anchorage are what the site adds to a bar the design cut: a lap
    // at every splice, a development length at every anchored end. Both come
    // from the row's own counts - the builder is the only place that knows a
    // column's main bar is spliced at every floor and a beam's bottom bar is
    // anchored at both ends - multiplied by the length the tree already holds.
    var lapKg = 0.0;
    var lapBars = 0;
    for (final e in schedules) {
      for (final r in e.rows) {
        if (!r.counted || r.laps <= 0) continue;
        lapBars += r.count * r.laps;
        lapKg += r.count * r.laps * (lapMm! / 1000) * barKgPerM(r.diameterMm);
      }
    }

    var anchorKg = 0.0;
    var anchorBars = 0;
    for (final e in schedules) {
      for (final r in e.rows) {
        if (!r.counted || r.anchorages <= 0) continue;
        final ld = ldMmFor?.call(r.diameterMm) ?? ldMm;
        if (ld == null) continue;
        anchorBars += r.count * r.anchorages;
        anchorKg +=
            r.count * r.anchorages * (ld / 1000) * barKgPerM(r.diameterMm);
      }
    }

    final laps = lapBars == 0
        ? SteelPart(
            name: 'laps',
            kg: null,
            computed: false,
            basis: lapMm == null
                ? 'no lap length for this project yet: the sheet lap rule is '
                      '800 mm for beams and 1.3 Ld (1040 mm) for columns'
                : 'the lap is ${lapMm.toStringAsFixed(0)} mm, but no row in '
                      'these schedules states that a bar is spliced yet, so no '
                      'bar is counted twice',
          )
        : SteelPart(
            name: 'laps',
            kg: lapKg,
            basis:
                '$lapBars laps at ${lapMm!.toStringAsFixed(0)} mm: the laps the '
                'rows state, times the lap length. The beam lap is the sheet\'s '
                'own cell FM8; a column lap is 1.3 Ld per bar (Bars!F48, 1040 mm '
                'on the sheet) and the schedule already carries it as its own '
                'splice row, so no column row states a lap here',
          );

    final anchorage = anchorBars == 0
        ? SteelPart(
            name: 'anchorage',
            kg: null,
            computed: false,
            basis: ldMm == null
                ? 'no development length for this project yet: Ld needs f_cu, '
                      'f_y and the bar surface'
                : 'Ld is ${ldMm.toStringAsFixed(0)} mm (cl. 4-2-5-1), but no row '
                      'in these schedules states an anchored end yet',
          )
        : SteelPart(
            name: 'anchorage',
            kg: anchorKg,
            basis:
                '$anchorBars anchored ends at '
                '${ldMm != null ? 'Ld ${ldMm.toStringAsFixed(0)} mm' : "each bar's own Ld"} '
                '(cl. 4-2-5-1, eq. 4-66 and table 4-9): the ends the rows state, '
                'times the development length',
          );

    final waste = SteelPart(
      name: 'waste',
      kg: designed * wastePercent / 100,
      basis:
          '${wastePercent.toStringAsFixed(0)} % of the designed steel: his own bill carries '
          'the same 8 % as its st_waste input (Tables!C81), applied row by row in BOQ E20 to E31 '
          'as D*(1+bq_misc/100)*(1+st_waste/100), which is why his gross E32 is 1.08 times his net '
          'D32. It is a practice allowance, not a code value: no clause of ECP 203 gives a steel '
          'waste percentage',
    );

    return SteelQuantity(
      parts: [
        SteelPart(
          name: 'designed',
          kg: designed,
          basis: 'the rows the schedules print, each at its own cut length',
        ),
        laps,
        anchorage,
        waste,
      ],
    );
  }
}
