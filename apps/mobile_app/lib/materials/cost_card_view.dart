// The cost card: the six quantities, the prices he entered, and the money.
//
// The numbers come from [CostCard], which takes its quantities from the cards
// that print them. This file formats and lays out; it computes nothing, so the
// figure beside a material and the figure in this card cannot disagree.

import 'package:material_ui/material_ui.dart';

import '../design/tokens.dart';
import '../l10n.dart';
import 'cost_card.dart';

/// The design's dash, the same character the material cards print when a number
/// does not exist. Never a zero: a zero is a price he entered.
const String kCostDash = '—';

class CostCardView extends StatelessWidget {
  const CostCardView({super.key, required this.card, this.onEnterPrices});

  final CostCard card;

  /// Opens the prices screen. The card never prices anything itself, so with no
  /// price entered it sends him to the screen that takes them.
  final VoidCallback? onEnterPrices;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final body = Theme.of(context).textTheme.bodyMedium;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: p.ground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr('MATERIAL COST'),
            style: body?.copyWith(fontWeight: FontWeight.w700, letterSpacing: 0.4),
          ),
          const SizedBox(height: 8),
          // No prices at all: a sentence and a way to the screen that takes
          // them. A column of dashes would read as a broken screen; the
          // sentence reads as something he can do.
          if (card.noPrices)
            _noPrices(context)
          else ...[
            for (final line in card.lines) _line(context, line),
            const SizedBox(height: 8),
            _total(context),
          ],
        ],
      ),
    );
  }

  Widget _noPrices(BuildContext context) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr('No prices are entered, so the card has no money to show. '
              'The quantities are the design\'s own; enter a price for each '
              'material and the cost follows.'),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: p.mutedDeep,
            height: 1.45,
          ),
        ),
        if (onEnterPrices != null)
          TextButton(
            onPressed: onEnterPrices,
            child: Text(tr('Enter prices')),
          ),
      ],
    );
  }

  Widget _line(BuildContext context, CostLine line) {
    final p = context.palette;
    final small = Theme.of(context).textTheme.bodySmall;
    final amount = line.amount;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: Text(
              tr(_itemName(line.item)),
              style: small?.copyWith(color: p.ink),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              line.quantity == null
                  ? kCostDash
                  : '${line.quantity!.toStringAsFixed(2)} ${line.item.unit}',
              style: small?.copyWith(color: p.mutedDeep),
              textAlign: TextAlign.end,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: Text(
              // A line with no price prints the dash, not a zero, and says why
              // under the card rather than inventing a number.
              amount == null ? kCostDash : amount.toStringAsFixed(0),
              style: small?.copyWith(
                color: amount == null ? p.mutedDeep : p.ink,
                fontWeight: amount == null ? FontWeight.w400 : FontWeight.w700,
              ),
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }

  Widget _total(BuildContext context) {
    final p = context.palette;
    final small = Theme.of(context).textTheme.bodySmall;
    final total = card.total;
    final left = card.unpricedCount;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                tr('Total'),
                style: small?.copyWith(
                  color: p.ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              total == null ? kCostDash : total.toStringAsFixed(0),
              style: small?.copyWith(
                color: p.ink,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        if (left > 0)
          Text(
            trf(
              '{0} of {1} lines have no price and are not in this total.',
              ['$left', '${card.lines.length}'],
            ),
            style: small?.copyWith(color: p.mutedDeep, height: 1.4),
          ),
      ],
    );
  }

  static String _itemName(CostItem item) => switch (item) {
    CostItem.concrete => 'Concrete',
    CostItem.steel => 'Steel',
    CostItem.cement => 'Cement',
    CostItem.sand => 'Sand',
    CostItem.gravel => 'Gravel',
    CostItem.brick => 'Brick',
  };
}
