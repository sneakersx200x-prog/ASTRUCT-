// The deck's five remaining cards: no engine, no number.
//
// The six KPI tiles have a test that proves a card with no board prints the
// dash. This is the same rule for the rest of the page - the plan, the ring,
// the elevation, the checks and the indicators - and it is written twice on
// purpose: once against the data the cards read, and once against the widgets,
// because a card can hold null and still print something.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:astruct/app_theme.dart';
import 'package:astruct/design/deck_checks.dart';
import 'package:astruct/design/deck_dashboard.dart';
import 'package:astruct/design/deck_donut.dart';
import 'package:astruct/design/deck_elevation.dart';
import 'package:astruct/design/deck_format.dart';
import 'package:astruct/design/deck_indicators.dart';
import 'package:astruct/design/deck_kpis.dart';
import 'package:astruct/design/deck_plan.dart';
import 'package:astruct/design/results_board.dart';
import 'package:astruct/design/results_quantities.dart';

Widget _frame(Widget child) => MaterialApp(
      theme: appTheme(Brightness.dark),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: SizedBox(width: 336, child: child),
            ),
          ),
        ),
      ),
    );

void main() {
  group('the data', () {
    test('with no project and no board, not one card holds a number', () {
      final DeckDashboardData data = DeckDashboardData(
        projectName: 'x',
        checks: const DeckChecks(
          rows: <BoardCheck>[],
          whyEn: 'no project is open',
          whyAr: 'مفيش مشروع مفتوح',
        ),
      );
      expect(data.board, isNull);
      expect(data.model, isNull);
      expect(data.hasProject, isFalse);

      // The six tiles.
      for (final DeckKpi k in deckKpis(data.board, isAr: true)) {
        expect(k.hasValue, isFalse, reason: k.key);
      }

      // The plan: no drawing and no figures.
      expect(data.plan.hasDrawing, isFalse);
      expect(data.plan.figures, isNull);

      // The ring: three datasets, none of them with a slice.
      final DeckDonut noBoard = DeckDonut.of();
      expect(noBoard.concrete!.hasSlices, isFalse);
      expect(noBoard.steel!.hasSlices, isFalse);
      expect(noBoard.cement!.hasSlices, isFalse);
      expect(noBoard.concrete!.total, 0);
      expect(noBoard.concrete!.missing(true), isNotNull);

      // The elevation.
      expect(data.elevation.hasDrawing, isFalse);
      expect(data.elevation.floors, isNull);
      expect(data.elevation.totalM, isNull);

      // The checks: no rows, and a reason instead.
      expect(data.checks.any, isFalse);
      expect(data.checks.why(true), isNotNull);

      // The indicators: three rows, none computed.
      final List<QuantityIndicator> noNumbers = DeckIndicators.rows();
      expect(noNumbers, isNotEmpty);
      for (final QuantityIndicator row in noNumbers) {
        expect(row.computed, isFalse);
        expect(row.band, isNull);
      }
    });

    test('the plan of no model is no plan, not the default building', () {
      expect(DeckPlan.of(null).hasDrawing, isFalse);
      expect(DeckPlan.of(null).figures, isNull);
      expect(DeckElevation.of(model: null).hasDrawing, isFalse);
    });
  });

  group('the widgets', () {
    testWidgets('the plan card prints five dashes and no drawing', (WidgetTester t) async {
      await t.pumpWidget(_frame(const DeckPlanCard(plan: DeckPlan.none, isAr: true)));
      expect(find.text(kDeckNoValue), findsNWidgets(5));
      expect(find.text('المسقط الإنشائي'), findsOneWidget);
      expect(find.textContaining('مفيش مشروع مفتوح'), findsWidgets);
    });

    testWidgets('the ring card says why it has no ring, and prints no rate',
        (WidgetTester t) async {
      await t.pumpWidget(_frame(DeckDonutCard(donut: DeckDonut.none, isAr: true)));
      // The concrete view is the one it opens on, and the engine has no reason
      // for it, so the card says the view has no data rather than drawing a
      // ring.
      expect(find.textContaining('مفيش بيانات'), findsOneWidget);
      expect(find.textContaining('%'), findsNothing);
    });

    testWidgets('the elevation card prints three dashes and no section',
        (WidgetTester t) async {
      await t.pumpWidget(
        _frame(const DeckElevationCard(elevation: DeckElevation.none, isAr: true)),
      );
      expect(find.text(kDeckNoValue), findsNWidgets(3));
      expect(find.textContaining('مفيش مشروع مفتوح'), findsWidgets);
    });

    testWidgets('the checks card prints the reason and no utilisation',
        (WidgetTester t) async {
      await t.pumpWidget(
        _frame(
          const DeckChecksCard(
            checks: DeckChecks(
              rows: <BoardCheck>[],
              whyEn: 'no check',
              whyAr: 'مفيش فحص اشتغل',
            ),
            isAr: true,
          ),
        ),
      );
      expect(find.text('مفيش فحص اشتغل'), findsOneWidget);
      expect(find.textContaining('%'), findsNothing);
    });

    testWidgets('the indicators card prints the dash and no rate',
        (WidgetTester t) async {
      await t.pumpWidget(
        _frame(DeckIndicatorsCard(indicators: DeckIndicators.rows(), isAr: true)),
      );
      expect(find.text(kDeckNoValue), findsNWidgets(3));
    });
  });
}
