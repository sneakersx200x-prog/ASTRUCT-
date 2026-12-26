// What the building costs in materials: the quantities the six cards print,
// the prices the man enters, and the product of the two.
//
// This file holds no quantity arithmetic of its own. A quantity comes from the
// card that prints it, which takes it from the engine; this file multiplies.
// A card that computed its own volume here would be the second source of a
// number the page already shows, and the two would drift the first time either
// changed - the same shape as two chains feeding one footing.
//
// Nothing is priced by default, and nothing unpriced counts as zero. A total
// that quietly counts an unpriced line at zero is a total that is wrong in the
// direction that costs him money. So:
//
//   * a line with a quantity and no price prints the design's dash, and says
//     it has no price;
//   * a total is printed only over the lines that are priced, and it says how
//     many it left out;
//   * with no price entered at all there is no total and no dash-per-line
//     wall - the card says the prices are not entered and points at the screen
//     that takes them.

/// The six materials the card prices, in the order the sheet's bill lists them.
enum CostItem { concrete, steel, cement, sand, gravel, brick }

extension CostItemWords on CostItem {
  /// The unit each line is sold in: concrete and the aggregates by the cubic
  /// metre, steel by the tonne, cement by the bag, brick by the piece.
  String get unit => switch (this) {
    CostItem.concrete => 'm3',
    CostItem.steel => 't',
    CostItem.cement => 'bag',
    CostItem.sand => 'm3',
    CostItem.gravel => 'm3',
    CostItem.brick => 'pcs',
  };

  /// The key a price is stored under in the project.
  String get priceKey => switch (this) {
    CostItem.concrete => 'price_concrete_m3',
    CostItem.steel => 'price_steel_t',
    CostItem.cement => 'price_cement_bag',
    CostItem.sand => 'price_sand_m3',
    CostItem.gravel => 'price_gravel_m3',
    CostItem.brick => 'price_brick_pcs',
  };
}

/// One line of the card: what the design produced, what he priced it at, and
/// the product when both exist.
class CostLine {
  const CostLine({
    required this.item,
    required this.quantity,
    required this.unitPrice,
  });

  final CostItem item;

  /// The number the material card prints. Null when the engine has none.
  final double? quantity;

  /// What he entered for one unit. Null when he has not entered it.
  final double? unitPrice;

  /// The line's money, or null when either half is missing. Never zero in
  /// place of a missing half: a zero is a price he entered.
  double? get amount {
    final q = quantity;
    final p = unitPrice;
    if (q == null || p == null) return null;
    return q * p;
  }

  /// True when the design gave a quantity and he has not priced it.
  bool get unpriced => quantity != null && unitPrice == null;

  /// True when the design has no quantity, priced or not.
  bool get noQuantity => quantity == null;
}

/// The card's state: the lines, and what can honestly be totalled.
class CostCard {
  CostCard(List<CostLine> lines) : lines = List.unmodifiable(lines);

  final List<CostLine> lines;

  /// The lines he has priced and the design has a quantity for.
  List<CostLine> get priced => [
    for (final l in lines)
      if (l.amount != null) l,
  ];

  /// True when he has entered no price at all - the state the card answers
  /// with a sentence and a direction, not with a column of dashes.
  bool get noPrices => lines.every((l) => l.unitPrice == null);

  /// The money over the lines that are priced, or null when none is. Null is
  /// "not computed", which is what a card with no prices must print.
  double? get total {
    if (priced.isEmpty) return null;
    var sum = 0.0;
    for (final l in priced) {
      sum += l.amount!;
    }
    return sum;
  }

  /// How many lines the total leaves out, so a total is never read as the
  /// whole bill.
  int get unpricedCount => lines.where((l) => l.unpriced).length;
}
