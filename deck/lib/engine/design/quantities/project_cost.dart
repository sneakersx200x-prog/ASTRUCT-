// What the building costs in materials: the quantities the bill prints, the
// prices he enters, and the product of the two.
//
// Ported from the old app's `materials/cost_card.dart`. That file's rule is the
// rule kept here, and it is the reason this is a separate file: it holds no
// quantity arithmetic of its own. A quantity comes from the bill, which takes
// it from the design; this file multiplies. A card that computed its own volume
// would be the second source of a number the page already shows, and the two
// would drift the first time either changed.
//
// Nothing is priced by default, and nothing unpriced counts as zero. A total
// that quietly counts an unpriced line at zero is a total that is wrong in the
// direction that costs him money. So:
//
//   * a line with a quantity and no price prints no amount, and says it has no
//     price;
//   * a total is printed only over the lines that are priced, and it says how
//     many it left out;
//   * with no price entered at all there is no total at all, and the card says
//     the prices are not entered.
import '../../input/project/project.dart';
import 'package:astruct/l10n/l10n.dart';
import 'project_materials.dart';
import 'quantity_board.dart';
import '../../../engine/input/project/storage_keys.dart';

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

  /// The name the line is printed under, in the page's language. The keys are
  /// the dictionary's own: 'Concrete', 'Steel', 'Cement', 'Sand', 'Bricks' were
  /// there, 'Gravel / dolomite' is this layer's.
  String get label => switch (this) {
    CostItem.concrete => tr('Concrete'),
    CostItem.steel => tr('Steel'),
    CostItem.cement => tr('Cement'),
    CostItem.sand => tr('Sand'),
    CostItem.gravel => tr('Gravel / dolomite'),
    CostItem.brick => tr('Bricks'),
  };

  /// The key a price is stored under in the project, from the registry.
  StorageKey get price => switch (this) {
    CostItem.concrete => StorageKey.costPriceConcreteM3,
    CostItem.steel => StorageKey.costPriceSteelT,
    CostItem.cement => StorageKey.costPriceCementBag,
    CostItem.sand => StorageKey.costPriceSandM3,
    CostItem.gravel => StorageKey.costPriceGravelM3,
    CostItem.brick => StorageKey.costPriceBrickPcs,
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

  /// The number the material card prints. Null when the design has none.
  final double? quantity;

  /// What he entered for one unit. Null when he has not entered it.
  final double? unitPrice;

  /// The line's money, or null when either half is missing. Never zero in place
  /// of a missing half: a zero is a price he entered.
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
  CostCard(List<CostLine> lines) : lines = List<CostLine>.unmodifiable(lines);

  final List<CostLine> lines;

  /// The project module the prices are stored under.
  static const String module = 'cost';

  /// The lines he has priced and the design has a quantity for.
  List<CostLine> get priced =>
      lines.where((l) => l.amount != null).toList(growable: false);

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

  /// How many lines the total leaves out because he has not priced them.
  int get unpricedCount => lines.where((l) => l.unpriced).length;

  /// How many lines have no quantity from the design at all.
  int get noQuantityCount => lines.where((l) => l.noQuantity).length;

  /// The card, from the bill and the prices the project holds.
  ///
  /// [concreteM3] and [steelKg] come from the bill, not from a parameter a
  /// caller could fill with a second number: the card is handed the board.
  static CostCard of({
    required QuantityBoard board,
    required ProjectMaterials? materials,
    required Project? project,
  }) {
    double? price(CostItem item) =>
        project?.get<num>(item.price)?.toDouble();

    final takeoff = materials?.takeoff;
    return CostCard(<CostLine>[
      CostLine(
        item: CostItem.concrete,
        quantity: board.concreteM3,
        unitPrice: price(CostItem.concrete),
      ),
      CostLine(
        item: CostItem.steel,
        // The bill's steel is kg; the steel is sold by the tonne.
        quantity: board.steelKg / 1000,
        unitPrice: price(CostItem.steel),
      ),
      // The four material lines are the takeoff's own numbers. Without a
      // takeoff they carry no quantity, which is the truth: the materials have
      // not been computed, and a zero would be a price of nothing.
      CostLine(
        item: CostItem.cement,
        quantity: takeoff?.cementBags,
        unitPrice: price(CostItem.cement),
      ),
      CostLine(
        item: CostItem.sand,
        quantity: takeoff?.sandTotalM3,
        unitPrice: price(CostItem.sand),
      ),
      CostLine(
        item: CostItem.gravel,
        quantity: takeoff?.gravelM3,
        unitPrice: price(CostItem.gravel),
      ),
      CostLine(
        item: CostItem.brick,
        quantity: takeoff?.bricksTotal,
        unitPrice: price(CostItem.brick),
      ),
    ]);
  }
}
