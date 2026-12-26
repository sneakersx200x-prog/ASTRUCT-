import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:astruct/app_state.dart';
import 'package:astruct/building_model.dart';
import 'package:astruct/design/dashboard_screen.dart';
import 'package:astruct/design/results_board.dart';
import 'package:astruct/design/tokens.dart';
import 'package:astruct/plan_editor/plan_doc.dart';
import 'package:astruct/materials/project_materials.dart';
import 'package:astruct/footing_engine.dart';
import 'package:astruct/aggregate_engine.dart';
import 'package:astruct/cover_inputs.dart' show AggregateType;
import 'package:astruct/results_board_feed.dart';

import 'app_frame.dart';

void main() {
  testWidgets('dashboard in Arabic, from the app frame', (tester) async {
    // The harness draws every glyph as a box until the fonts are loaded, and a
    // screen of boxes is not a picture of his screen.
    await loadAppFonts();
    AppState.instance.setLanguage('ar');
    addTearDown(() => AppState.instance.setLanguage('en'));
    final results = footingsForModel(
      BuildingModel(),
      config: sampleFootingsConfig,
    ).results;
    final checks = [
      for (final r in results)
        BoardCheck(
          element: r.code,
          label: 'ضغط التربة',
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
    tester.view.physicalSize = const Size(420, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        // The app root sets the direction from the language; a shot that skips
        // it draws an Arabic screen laid out left to right.
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: SheetScope(
          palette: SheetPalette.dark,
          child: DashboardScreen(
            concreteM3: results.fold(0.0, (a, r) => a + r.concreteM3),
            steelKg: results.fold(0.0, (a, r) => a + r.kgTotal),
            formworkM2: results.fold(0.0, (a, r) => a + r.formworkM2),
            footings: results.length,
            checks: checks,
            eightChecks: {
              'column dimension': boardRowsFromColumnDimensions([
                columnDimensionCheck(
                  leastMm: 500,
                  kind: AggregateType.siliceous,
                  fireHours: null,
                ),
              ]),
            },
            plan: doc,
            projectLabel: 'شبكة تجريبية',
            floors: 5,
            widthM: 5,
            depthM: 6,
            steelByElement: const {'Footing': 1875.7},
            concreteByElement: const {'Footing': 41.3},
            boardFamilies: const [
              'levels',
              'chain',
              'footing bearing',
              'aggregate',
              'clear spacing',
              'column dimension',
              'deflection',
              'stair',
              'joint',
              'ribbed span',
              'seismic',
              'stability',
            ],
            boardConnected: const {'levels', 'chain', 'footing bearing'},
            materials: projectMaterialsFor(
              project: null,
              rcConcreteM3: 289.5,
              pileCapM3: 62.7,
              perimeterM: 54,
              planAreaM2: 180,
              floors: 5,
              beamSoffitAreaM2: 432.2,
            ),
          ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(DashboardScreen),
      matchesGoldenFile('goldens/dashboard_ar_board.png'),
    );

    // The eight-check card sits under the element board: scroll to the end of
    // the list and shoot what the man sees when he goes looking for it.
    await tester.drag(find.byType(ListView).first, const Offset(0, -1600));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(DashboardScreen),
      matchesGoldenFile('goldens/dashboard_ar_eight.png'),
    );
  });
}
