// One KPI card, drawn the way the deck draws it: a small marked tile, the
// name, the number with its unit, and a meter under it.
//
// The card never invents a number. A value the engines did not produce prints a
// dash, and the meter is left empty, because a card showing a plausible figure
// on a project that has not been computed is a lie the reader cannot see.
import 'package:material_ui/material_ui.dart';

import 'deck_kpis.dart';
import 'system/tokens.dart';

class DeckKpiCard extends StatelessWidget {
  const DeckKpiCard({
    super.key,
    required this.kpi,
    required this.isAr,
    this.accent,
    this.fraction,
  });

  final DeckKpi kpi;
  final bool isAr;

  /// The colour of the tile's mark. Data only, never the interface.
  final Color? accent;

  /// How full the meter is, 0 to 1, or null when there is nothing to compare.
  final double? fraction;

  @override
  Widget build(BuildContext context) {
    final Palette p = Palette.of(Theme.of(context).brightness);
    final Color ink = accent ?? p.info;
    final String label = isAr ? kpi.labelAr : kpi.labelEn;
    final String unit = isAr ? kpi.unitAr : kpi.unitEn;
    final String? note = isAr ? kpi.noteAr : kpi.noteEn;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: ink.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(color: ink.withValues(alpha: 0.32)),
                ),
                child: Icon(_iconFor(kpi.key), size: 14, color: ink),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: p.textSecondary),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Text(
                kpi.value ?? kNoValue,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  color: kpi.hasValue ? p.textPrimary : p.textSecondary,
                ),
              ),
              if (kpi.hasValue) ...<Widget>[
                const SizedBox(width: 4),
                Text(unit, style: TextStyle(fontSize: 11, color: p.textSecondary)),
              ],
            ],
          ),
          if (note != null) ...<Widget>[
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(note, maxLines: 1, style: TextStyle(fontSize: 10.5, color: p.textSecondary)),
            ),
          ],
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: SizedBox(
              height: 3,
              child: Row(
                children: <Widget>[
                  Expanded(
                    flex: ((fraction ?? 0) * 100).round().clamp(0, 100),
                    child: ColoredBox(color: ink),
                  ),
                  Expanded(
                    flex: 100 - ((fraction ?? 0) * 100).round().clamp(0, 100),
                    child: ColoredBox(color: p.border),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The mark is the element, not a decoration: concrete, steel, cement, sand,
  /// gravel and bricks each read the same way on every card in the app.
  static IconData _iconFor(String key) => switch (key) {
        'concrete' => Icons.grid_view_rounded,
        'steel' => Icons.view_week_rounded,
        'cement' => Icons.inventory_2_outlined,
        'sand' => Icons.waves_rounded,
        'gravel' => Icons.hexagon_outlined,
        'bricks' => Icons.dashboard_customize_outlined,
        _ => Icons.square_outlined,
      };
}
