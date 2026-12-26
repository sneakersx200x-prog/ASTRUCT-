import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/materials/cost_card.dart';

void main() {
  const concrete = CostItem.concrete;
  const steel = CostItem.steel;

  test('a total counts only the lines he priced, and says how many it left out', () {
    final card = CostCard(const [
      CostLine(item: concrete, quantity: 335.25, unitPrice: 1200),
      CostLine(item: steel, quantity: 15.25, unitPrice: null),
    ]);
    expect(card.total, closeTo(402300.0, 1e-6));
    expect(card.unpricedCount, 1);
    // The unpriced line is not zero money: it has no money at all.
    expect(card.lines[1].amount, isNull);
    expect(card.lines[1].amount, isNot(0.0));
  });

  test('no prices entered is no total, not a total of zero', () {
    final card = CostCard(const [
      CostLine(item: concrete, quantity: 335.25, unitPrice: null),
      CostLine(item: steel, quantity: 15.25, unitPrice: null),
    ]);
    expect(card.noPrices, isTrue);
    expect(card.total, isNull);
  });

  test('a line with no quantity is not priced even when he entered a price', () {
    final card = CostCard(const [
      CostLine(item: concrete, quantity: null, unitPrice: 1200),
      CostLine(item: steel, quantity: 15.25, unitPrice: 40000),
    ]);
    expect(card.lines.first.amount, isNull);
    expect(card.lines.first.unpriced, isFalse);
    expect(card.lines.first.noQuantity, isTrue);
    expect(card.total, closeTo(610000.0, 1e-6));
  });
}
