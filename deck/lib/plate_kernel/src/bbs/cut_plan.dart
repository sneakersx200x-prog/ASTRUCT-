import 'dart:math' as math;

/// The bar stock the site buys, mm.
///
/// Two lengths, and they are an input rather than a constant folded into a
/// length: a 9.50 m bar comes out of one 12 m bar with no splice, and the same
/// bar from 6 m stock needs one. A schedule that assumes 12 m is a schedule for
/// one supplier.
const List<double> kStockLengthsMm = [6000, 12000];

/// One bar to cut: its mark, its diameter, the length it is cut to, and how
/// many of it the design calls for.
class CutItem {
  const CutItem({
    required this.mark,
    required this.diameterMm,
    required this.lengthMm,
    required this.count,
  });

  final String mark;
  final double diameterMm;
  final double lengthMm;
  final int count;

  double get totalMm => lengthMm * count;
}

/// One stock bar and the pieces cut from it.
class StockBar {
  const StockBar({
    required this.diameterMm,
    required this.stockMm,
    required this.pieces,
  });

  final double diameterMm;
  final double stockMm;

  /// The lengths cut from this bar, in the order they were placed.
  final List<double> pieces;

  double get usedMm => pieces.fold(0.0, (a, b) => a + b);

  /// What is left of the bar: offcut, and it is not free.
  double get wasteMm => stockMm - usedMm;
}

/// The cut plan for one diameter.
class DiameterPlan {
  const DiameterPlan({
    required this.diameterMm,
    required this.stockMm,
    required this.bars,
  });

  final double diameterMm;
  final double stockMm;
  final List<StockBar> bars;

  double get stockTotalMm => stockMm * bars.length;
  double get usedMm => bars.fold(0.0, (a, b) => a + b.usedMm);

  /// The waste of this plan, mm, and it is the sum of the offcuts: a plan that
  /// printed only a percentage would hide a 2 m offcut in a number nobody can
  /// buy against.
  double get wasteMm => stockTotalMm - usedMm;

  double get wasteFraction => stockTotalMm == 0 ? 0 : wasteMm / stockTotalMm;

  int get pieceCount => bars.fold(0, (a, b) => a + b.pieces.length);
}

/// One diameter cut from every stock length that can carry it, so the reader
/// sees which is cheaper instead of being told.
class StockOption {
  const StockOption({
    required this.diameterMm,
    required this.stockMm,
    required this.bars,
    required this.wasteMm,
    required this.chosen,
  });

  final double diameterMm;
  final double stockMm;
  final int bars;
  final double wasteMm;
  final bool chosen;

  double get wasteFraction => stockMm * bars == 0 ? 0 : wasteMm / (stockMm * bars);
}

/// The whole plan, by diameter.
class CutPlan {
  const CutPlan({
    required this.byDiameter,
    required this.unusable,
    this.options = const [],
  });

  final List<DiameterPlan> byDiameter;

  /// Every stock length tried for every diameter, with the one taken marked:
  /// a plan that says «12 m» without saying what 6 m would have cost is a
  /// decision the reader cannot check.
  final List<StockOption> options;

  /// Pieces that do not fit any stock length, with the reason. A bar longer
  /// than the longest stock is a splice or a special order, and either way it is
  /// not a number the plan may invent.
  final List<String> unusable;

  int get barCount => byDiameter.fold(0, (a, p) => a + p.bars.length);
  double get stockTotalMm => byDiameter.fold(0.0, (a, p) => a + p.stockTotalMm);
  double get usedMm => byDiameter.fold(0.0, (a, p) => a + p.usedMm);
  double get wasteMm => stockTotalMm - usedMm;
  double get wasteFraction => stockTotalMm == 0 ? 0 : wasteMm / stockTotalMm;

  /// The plan for [items], cutting each diameter from the stock length that
  /// wastes least - and where two lengths waste the same, the one that uses
  /// fewer bars, because every extra bar is a cut and a label on site.
  ///
  /// First fit decreasing: the longest pieces first, each into the first stock
  /// bar it fits. It is not the optimum in the mathematical sense, and it is the
  /// rule a steel fixer actually works to - longest first, then fill.
  static CutPlan of(List<CutItem> items, {List<double> stockMm = kStockLengthsMm}) {
    final byDia = <String, List<CutItem>>{};
    final unusable = <String>[];
    for (final it in items) {
      if (it.count <= 0) continue;
      if (it.lengthMm <= 0) {
        unusable.add('${it.mark}: a cut length of ${it.lengthMm} mm');
        continue;
      }
      final longest = stockMm.reduce(math.max);
      if (it.lengthMm > longest) {
        unusable.add(
          '${it.mark}: ${it.lengthMm.toStringAsFixed(0)} mm is longer than the '
          'longest stock bar (${longest.toStringAsFixed(0)} mm) - it needs a '
          'splice or a special order, and the plan does not invent one',
        );
        continue;
      }
      (byDia['${it.diameterMm}'] ??= []).add(it);
    }

    final plans = <DiameterPlan>[];
    final options = <StockOption>[];
    for (final entry in byDia.entries) {
      final dia = double.parse(entry.key);
      final longest = entry.value.map((e) => e.lengthMm).reduce(math.max);
      final tried = <DiameterPlan>[
        for (final s in stockMm)
          if (s >= longest) _pack(dia, s, entry.value),
      ];
      if (tried.isEmpty) continue;
      final best = tried.reduce((a, b) =>
          a.wasteMm < b.wasteMm - 1e-9 ||
                  (a.wasteMm <= b.wasteMm + 1e-9 && a.bars.length <= b.bars.length)
              ? a
              : b);
      plans.add(best);
      for (final t in tried) {
        options.add(StockOption(
          diameterMm: dia,
          stockMm: t.stockMm,
          bars: t.bars.length,
          wasteMm: t.wasteMm,
          chosen: identical(t, best),
        ));
      }
    }
    plans.sort((a, b) => a.diameterMm.compareTo(b.diameterMm));
    return CutPlan(byDiameter: plans, unusable: unusable, options: options);
  }

  static DiameterPlan _pack(double dia, double stock, List<CutItem> items) {
    final pieces = <double>[
      for (final it in items)
        for (var i = 0; i < it.count; i++) it.lengthMm,
    ]..sort((a, b) => b.compareTo(a));

    final bars = <StockBar>[];
    final open = <int, List<double>>{}; // bar index -> pieces
    for (final p in pieces) {
      var placed = false;
      for (var i = 0; i < bars.length; i++) {
        final used = open[i]!.fold(0.0, (a, b) => a + b);
        if (used + p <= stock + 1e-9) {
          open[i]!.add(p);
          placed = true;
          break;
        }
      }
      if (!placed) {
        final i = bars.length;
        bars.add(StockBar(diameterMm: dia, stockMm: stock, pieces: const []));
        open[i] = [p];
      }
    }
    final out = [
      for (var i = 0; i < bars.length; i++)
        StockBar(diameterMm: dia, stockMm: stock, pieces: open[i]!),
    ];
    return DiameterPlan(diameterMm: dia, stockMm: stock, bars: out);
  }
}
