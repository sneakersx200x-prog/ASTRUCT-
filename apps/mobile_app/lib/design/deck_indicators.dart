// The deck's quantity-indicators card: the rates a reviewer checks a takeoff
// with, each divided from two engine numbers.
//
// The card itself already exists in the app - `QuantityIndicatorsCard` - and it
// prints "not computed" for a rate the engines cannot make. This file is the
// one place that feeds it, so the dashboard and any other page that shows the
// card read the same three rates from the same two numbers, and a rate with no
// engine behind it arrives as null instead of as a plausible figure.
//
// The reference band is left empty on purpose. The deck draws one, but no cell
// in the workbook and no clause in the code names a usual range for these
// rates, so the card says "band: no source" rather than drawing a band nobody
// could check.
import 'package:material_ui/material_ui.dart';

import 'results_quantities.dart';

class DeckIndicators {
  const DeckIndicators._();

  /// The card's rows, from the takeoff's own three totals.
  ///
  /// [concreteM3], [steelKg] and [builtAreaM2] are the board's; [builtVolumeM3]
  /// is the model's floors times the plan area times the storey height. A null
  /// input stays null: the row prints the dash and says the engine has no
  /// number for it.
  static List<QuantityIndicator> rows({
    double? concreteM3,
    double? steelKg,
    double? builtAreaM2,
    double? builtVolumeM3,
  }) =>
      QuantityIndicators.fromEngine(
        concreteM3: concreteM3,
        steelKg: steelKg,
        builtAreaM2: builtAreaM2,
        builtVolumeM3: builtVolumeM3,
      );
}

/// The card, with the deck's title in the reader's language.
class DeckIndicatorsCard extends StatelessWidget {
  const DeckIndicatorsCard({
    super.key,
    required this.indicators,
    required this.isAr,
  });

  final List<QuantityIndicator> indicators;
  final bool isAr;

  @override
  Widget build(BuildContext context) {
    return QuantityIndicatorsCard(
      indicators: indicators,
      titleEn: 'Quantity indicators',
      titleAr: 'مؤشرات الكميات',
      subtitleEn: 'Per square metre and per cubic metre, from the project engine',
      subtitleAr: 'لكل متر مربع ولكل متر مكعب، من محرك المشروع',
    );
  }
}
