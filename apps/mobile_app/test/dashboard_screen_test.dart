import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/building_model.dart';
import 'package:astruct/design/dashboard_screen.dart';
import 'package:astruct/design/results_board.dart';
import 'package:astruct/l10n.dart';
import 'package:astruct/materials/project_materials.dart';
import 'package:astruct/design/tokens.dart';
import 'package:astruct/footing_engine.dart';
import 'package:astruct/plan_editor/plan_doc.dart';

/// The dashboard on the same building the app designs: the cards, the checks
/// and the plan read one model, so a number on one panel cannot belong to a
/// different building from the drawing beside it.
void main() {
  testWidgets('the dashboard reads one building, and the module list opens', (
    tester,
  ) async {
    final results = footingsForModel(
      BuildingModel(),
      config: sampleFootingsConfig,
    ).results;
    final checks = [
      for (final r in results)
        BoardCheck(
          element: r.code,
          label: 'bearing pressure',
          value: '${r.puKN.toStringAsFixed(0)} kN',
          utilisation: r.utilisation,
          rule: BoardRule.floor,
          providedValue: r.puKN,
          state: r.utilisation > 1.0 ? BoardState.fail : BoardState.ok,
          note: 'footing code/model not otherwise verified',
        ),
    ];
    var doc = PlanDoc.empty;
    doc = doc.addColumn(const Offset(0, 0), sizeM: 0.5);
    doc = doc.addColumn(const Offset(5, 0), sizeM: 0.5);
    doc = doc.addWall(const Offset(0, 0), const Offset(5, 0), thicknessM: 0.25);

    // A phone-shaped window, tall enough that the whole list is laid out: a
    // panel that is only off-screen has not failed to render.
    tester.view.physicalSize = const Size(400, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: SheetScope(
          palette: SheetPalette.dark,
          child: DashboardScreen(
            concreteM3: results.fold<double>(0.0, (a, r) => a + (r.concreteM3 ?? 0)),
            steelKg: results.fold<double>(0.0, (a, r) => a + (r.kgTotal ?? 0)),
            formworkM2: results.fold<double>(0.0, (a, r) => a + (r.formworkM2 ?? 0)),
            footings: results.length,
            checks: checks,
            plan: doc,
            projectLabel: 'SAMPLE GRID',
            floors: 5,
            widthM: 5,
            depthM: 6,
            steelByElement: const {'Footing': 1875.7},
            concreteByElement: const {'Footing': 41.3},
            materials: _sheetMaterials(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // The panels are on the screen, and the check state is a word.
    expect(find.text('CHECKS'), findsOneWidget);
    expect(find.text('LIVE PLAN'), findsOneWidget);
    // The counter is a template with its numbers in their own run, so a
    // right-to-left line does not reorder them into each other.
    expect(
      find.text(
        '${ltrIsolate('${results.length}')} checks · '
        '${ltrIsolate('0')} failing',
      ),
      findsOneWidget,
    );
    expect(find.text('PASS'), findsNWidgets(results.length));
    // The utilisation printed is the engine's own number, to two places.
    expect(
      find.textContaining(results.first.utilisation.toStringAsFixed(2)),
      findsWidgets,
    );
    // The plan is the project's, not an empty canvas.
    expect(
      find.text(
        '${ltrIsolate('2')} columns, ${ltrIsolate('1')} walls',
      ),
      findsOneWidget,
    );

    // The module list is the app's own catalogue, and the drawer reaches it.
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    expect(find.text('MODULES'), findsOneWidget);
    expect(find.text('Beams'), findsOneWidget);
    expect(find.text('Reports'), findsWidgets);
  });
}

/// The material cards' numbers for this fixture: the building his workbook
/// holds, so a recorded screen shows the sheet's figures rather than dashes.
ProjectMaterials _sheetMaterials() => projectMaterialsFor(
  project: null,
  rcConcreteM3: 289.5,
  pileCapM3: 62.7,
  perimeterM: 54,
  planAreaM2: 180,
  floors: 5,
  beamSoffitAreaM2: 432.2,
);
