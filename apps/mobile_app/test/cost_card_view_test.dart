import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/app_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:astruct/materials/cost_card.dart';
import 'package:astruct/materials/cost_card_view.dart';

import 'app_frame.dart';

Widget _host(Widget child) => appFrame(
  Scaffold(body: Center(child: SizedBox(width: 380, child: child))),
);

void main() {
  testWidgets('with no prices the card says so and points at the prices screen', (
    tester,
  ) async {
    var tapped = 0;
    await tester.pumpWidget(
      _host(
        CostCardView(
          card: CostCard(const [
            CostLine(item: CostItem.concrete, quantity: 335.25, unitPrice: null),
          ]),
          onEnterPrices: () => tapped++,
        ),
      ),
    );
    expect(find.textContaining('No prices are entered'), findsOneWidget);
    expect(find.text('Enter prices'), findsOneWidget);
    // No total of zero: there is no total at all.
    expect(find.text('0'), findsNothing);
    await tester.tap(find.text('Enter prices'));
    expect(tapped, 1);
  });

  testWidgets('an unpriced line prints the dash and the total says what it left out', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        CostCardView(
          card: CostCard(const [
            CostLine(item: CostItem.concrete, quantity: 335.25, unitPrice: 1200),
            CostLine(item: CostItem.steel, quantity: 15.25, unitPrice: null),
          ]),
        ),
      ),
    );
    expect(find.text(kCostDash), findsWidgets);
    // The one priced line is the total, so the number appears twice: on its
    // own row and in the total.
    expect(find.text('402300'), findsNWidgets(2));
    expect(find.textContaining('have no price'), findsOneWidget);
  });

  testWidgets('the card renders for the eye', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 460));
    await tester.pumpWidget(
      _host(
        CostCardView(
          card: CostCard(const [
            CostLine(item: CostItem.concrete, quantity: 335.25, unitPrice: 1200),
            CostLine(item: CostItem.steel, quantity: 15.25, unitPrice: 40000),
            CostLine(item: CostItem.cement, quantity: 8.20, unitPrice: null),
            CostLine(item: CostItem.sand, quantity: 353.81, unitPrice: 260),
            CostLine(item: CostItem.gravel, quantity: 120.40, unitPrice: 310),
            CostLine(item: CostItem.brick, quantity: 12400, unitPrice: 1.9),
          ]),
        ),
      ),
    );
    await expectLater(
      find.byType(CostCardView),
      matchesGoldenFile('goldens/cost_card_view.png'),
    );
  });
}
