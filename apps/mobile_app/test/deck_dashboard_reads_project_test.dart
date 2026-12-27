// The deck's cards read the project, and two buildings make two different
// cards.
//
// A card that ignores the engine renders the same picture for every project,
// and a golden alone would not catch it - the golden was taken from the same
// card. So this file does the two things the app's testing notes ask for: it
// traces each card's number back to the engine call that produced it, and it
// builds the same card twice from two different buildings and fails when the
// two come out the same.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/app_state.dart';
import 'package:astruct/bar_schedule.dart';
import 'package:astruct/building_model.dart';
import 'package:astruct/cover_inputs.dart';
import 'package:astruct/footing_engine.dart';
import 'package:astruct/materials/building_concrete.dart';
import 'package:astruct/materials/project_cost.dart';
import 'package:astruct/materials/steel_schedule.dart';
import 'package:astruct/design/deck_dashboard.dart';
import 'package:astruct/design/deck_donut.dart';
import 'package:astruct/design/deck_elevation.dart';
import 'package:astruct/design/deck_indicators.dart';
import 'package:astruct/design/deck_plan.dart';

import 'results_project_fixture.dart';

void main() {
  test('every card on the page traces to the engine that produced it', () {
    villaWithInputs();
    final BuildingModel m = AppState.instance.model;
    final DeckDashboardData data = DeckDashboardData.read();

    expect(data.hasProject, isTrue);
    expect(data.projectName, AppState.instance.project!.name);

    // ---- the six tiles: the takeoff's board, and nothing else.
    final board = projectCost().board!;
    expect(data.board!.concreteM3, closeTo(board.concreteM3!, 1e-9));
    expect(data.board!.steelKg, closeTo(board.steelKg!, 1e-9));

    // ---- the plan: the model's own spans, columns and slab.
    final DeckPlanFigures f = data.plan.figures!;
    expect(data.plan.hasDrawing, isTrue);
    expect(f.xSpans, m.xSpans);
    expect(f.ySpans, m.ySpans);
    expect(f.columnsPerFloor, m.columns.length);
    expect(f.slabMm, closeTo(m.slabThicknessM * 1000, 1e-9));

    // ---- the ring: the tile's total, split by the building's own four parts.
    final FootingsDesign design = footingsForModel(
      m,
      config: footingsConfigFromAppState(),
    );
    final double pads = design.results.fold<double>(
      0,
      (double a, FootingResult r) => a + r.concreteM3,
    );
    final BuildingConcreteParts parts =
        buildingConcreteParts(m, footingsConcreteM3: pads);
    expect(data.donut.concrete!.total, closeTo(board.concreteM3!, 1e-6));
    expect(
      data.donut.concrete!.slices.first.value / data.donut.concrete!.total,
      closeTo(parts.slabsM3 / parts.totalM3, 1e-9),
    );

    // ---- the steel ring: the bar schedule's own rows, summed by bar.
    final SteelScheduleInputs inputs =
        SteelScheduleInputs.fromAppState(model: m);
    final ScheduleSet set = buildScheduleSet(inputs);
    var countedKg = 0.0;
    for (final ElementSchedule e in set.building) {
      for (final BarScheduleRow r in e.rows) {
        if (!r.counted || r.diameterMm <= 0) continue;
        countedKg += r.weightKg;
      }
    }
    expect(data.donut.steel!.total * 1000, closeTo(countedKg, 1e-6));
    expect(data.donut.steel!.slices, isNotEmpty);

    // ---- the cement ring: the takeoff's own four uses.
    expect(
      data.donut.cement!.total,
      closeTo(
        board.cementByUse.values.fold<double>(0, (double a, double b) => a + b),
        1e-9,
      ),
    );

    // ---- the elevation: the model's floors and storey height.
    expect(data.elevation.floors, m.floors);
    expect(
      data.elevation.totalM,
      closeTo(m.floors * m.storeyHeightM, 1e-9),
    );
    expect(data.elevation.padWidthM, isNotNull);

    // ---- the checks: the slab minimum is the code's, from the covers.
    final CoverInputs covers = coverInputsFromAppState();
    expect(data.checks.rows, isNotEmpty);
    expect(
      data.checks.rows.first.value,
      '${(m.slabThicknessM * 1000).round()} mm',
    );
    expect(
      data.checks.rows.first.minLimit,
      '${covers.slabMinimumThicknessMm.round()} mm',
    );

    // ---- the indicators: the board's two totals over the built area.
    final double builtArea = board.builtAreaM2;
    final dynamic concreteRate = data.indicators.first;
    expect(concreteRate.value, closeTo(board.concreteM3! / builtArea, 1e-9));
  });

  test('two buildings, two cards: the cards read the model', () {
    final DeckPlan small = DeckPlan.of(
      BuildingModel(xSpans: const <double>[5, 5], ySpans: const <double>[6]),
    );
    final DeckPlan large = DeckPlan.of(
      BuildingModel(
        xSpans: const <double>[4, 4, 4, 4],
        ySpans: const <double>[5, 5, 5],
        floors: 3,
        slabThicknessM: 0.16,
      ),
    );
    expect(small.figures!.columnsPerFloor, isNot(large.figures!.columnsPerFloor));
    expect(small.figures!.slabMm, isNot(large.figures!.slabMm));
    expect(small.figures!.widthM, isNot(large.figures!.widthM));

    final DeckElevation short = DeckElevation.of(
      model: BuildingModel(floors: 2, storeyHeightM: 3.0),
    );
    final DeckElevation tall = DeckElevation.of(
      model: BuildingModel(floors: 6, storeyHeightM: 3.6),
    );
    expect(short.totalM, closeTo(6.0, 1e-9));
    expect(tall.totalM, closeTo(21.6, 1e-9));

    final DeckDonut none = DeckDonut.of();
    expect(none.concrete!.hasSlices, isFalse);
    expect(none.steel!.hasSlices, isFalse);
    expect(none.cement!.hasSlices, isFalse);

    final DeckDonut some = DeckDonut.of(
      parts: const BuildingConcreteParts(
        slabsM3: 120,
        beamsM3: 40,
        columnsM3: 30,
        footingsM3: 20,
      ),
    );
    expect(some.concrete!.hasSlices, isTrue);
    expect(some.concrete!.total, closeTo(210, 1e-9));
    expect(some.concrete!.slices.length, 4);
  });

  test('a rate with no input is not computed, not zero', () {
    for (final row in DeckIndicators.rows()) {
      expect(row.computed, isFalse);
      expect(row.value, isNull);
    }
    final rows = DeckIndicators.rows(concreteM3: 100, steelKg: 8000, builtAreaM2: 0);
    expect(rows.first.computed, isFalse, reason: 'no area, no rate');
    expect(rows[1].computed, isTrue, reason: 'steel per cubic metre needs no area');
    final noVolume = DeckIndicators.rows(concreteM3: 0, steelKg: 8000, builtAreaM2: 100);
    expect(noVolume[1].computed, isFalse, reason: 'no concrete, no steel rate');
  });
}
