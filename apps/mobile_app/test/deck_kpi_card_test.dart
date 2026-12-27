// The card shows the engine's number, or a dash. Never a sample.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:astruct/app_theme.dart';
import 'package:astruct/design/deck_kpi_card.dart';
import 'package:astruct/design/deck_kpis.dart';

Widget _frame(Widget child) => MaterialApp(
      theme: appTheme(Brightness.dark),
      home: Scaffold(body: Center(child: SizedBox(width: 160, child: child))),
    );

void main() {
  testWidgets('a card with no source prints a dash and no unit', (WidgetTester t) async {
    final DeckKpi kpi = deckKpis(null, isAr: false).first;
    await t.pumpWidget(_frame(DeckKpiCard(kpi: kpi, isAr: false)));
    expect(find.text('—'), findsOneWidget);
    expect(find.text('m³'), findsNothing);
  });

  testWidgets('a card with a number prints the number and its unit', (WidgetTester t) async {
    const DeckKpi kpi = DeckKpi(
      key: 'concrete',
      labelEn: 'RC concrete',
      labelAr: 'الخرسانة المسلحة',
      value: '275.0',
      unitEn: 'm³',
      unitAr: 'م³',
    );
    await t.pumpWidget(_frame(DeckKpiCard(kpi: kpi, isAr: false)));
    expect(find.text('275.0'), findsOneWidget);
    expect(find.text('m³'), findsOneWidget);
    expect(find.text('—'), findsNothing);
  });

  testWidgets('the Arabic card carries the Arabic name', (WidgetTester t) async {
    final DeckKpi kpi = deckKpis(null, isAr: true).first;
    await t.pumpWidget(_frame(DeckKpiCard(kpi: kpi, isAr: true)));
    expect(find.text('الخرسانة المسلحة'), findsOneWidget);
  });
}
