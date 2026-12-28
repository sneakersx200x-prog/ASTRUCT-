// The steel bill, as a widget rather than a screen.
//
// It takes a [ModelDesign] and nothing else: no Scaffold, no AppState, no
// project. That is deliberate - a second quantities screen would be the same
// defect as two columns screens, and this has to be droppable into whichever
// results page merges first.
//
// Two things it refuses to do:
//
//  * print a number it does not have. A design that stopped has a null board,
//    and the card prints the reasons from `gaps` instead of a total with a
//    silent zero in it.
//  * judge a top mesh nobody called. بند ٩'s verdict needs a bar line, so the
//    card takes one as a parameter; without it the verdict is cannotBeChecked
//    with its reason, which is the same shape as every other missing input in
//    this app.
import 'package:flutter/material.dart';

import '../engine/design/model/design_the_model.dart';
import '../engine/design/quantities/quantity_board.dart';
import '../engine/design/slab/slab_panels_for_model.dart';
import '../engine/design/slab/slab_top_mesh.dart';
import '../l10n/l10n.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import 'section_card.dart';

/// The steel section of the bill, and the slab's top mesh beside it.
class SteelBillCard extends StatelessWidget {
  const SteelBillCard({
    Key? key,
    required this.design,
    this.meshBarMm,
    this.meshSpacingMm,
  }) : super(key: key);

  final ModelDesign design;

  /// The top mesh the engineer called, mm. Null until it is called, which is
  /// not the same as a mesh of zero.
  final double? meshBarMm;
  final double? meshSpacingMm;

  /// The card's own text style. It reads the theme, not `ts`, because `ts`
  /// asks the AppState for the page's language and this widget is built to sit
  /// on a results page that owns its own state.
  TextStyle _s(
    BuildContext c, {
    double size = 13,
    FontWeight weight = FontWeight.w400,
    Color? color,
  }) =>
      (Theme.of(c).textTheme.bodyMedium ?? const TextStyle()).copyWith(
        fontSize: size,
        fontWeight: weight,
        color: color,
      );

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final QuantityBoard? board = design.board;
    final List<QuantityLine> steel = board == null
        ? const <QuantityLine>[]
        : board
              .sectionById('steel')
              ?.parts
              .where((QuantityLine l) => !l.isTotal)
              .toList(growable: false) ??
          const <QuantityLine>[];

    return SectionCard(
      title: tr('Steel'),
      subtitle: board == null
          ? tr('not computed')
          : '${board.steelKg.toStringAsFixed(0)} kg · '
                '${board.steelTonnes.toStringAsFixed(2)} t',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (board == null)
            _notComputed(context, t)
          else ...<Widget>[
            for (final QuantityLine l in steel) _line(context, t, l),
            if (steel.isEmpty) _notComputed(context, t),
          ],
          const SizedBox(height: 12),
          _topMesh(context, t),
        ],
      ),
    );
  }

  /// The design stopped. The reasons are the design's own, one per line, and
  /// there is no zero anywhere on this branch.
  Widget _notComputed(BuildContext context, AppTokens t) {
    final List<String> gaps = design.gaps;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          tr('Not computed: the design stopped before the bill'),
          style: _s(context, size: 13, weight: FontWeight.w600),
        ),
        for (final String g in gaps)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('· $g',
                style: _s(context, size: 12, color: t.muted)),
          ),
        if (gaps.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('· ${tr('the bill was not built')}',
                style: _s(context, size: 12, color: t.muted)),
          ),
      ],
    );
  }

  Widget _line(BuildContext context, AppTokens t, QuantityLine l) {
    final String amount = l.amount == null
        ? tr('not measured')
        : '${l.amount!.toStringAsFixed(1)} ${l.unit}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(l.label, style: _s(context, size: 13)),
                if (l.amount == null && l.missing != null)
                  Text(l.missing!,
                      style: _s(context, size: 11.5, color: t.muted)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(amount,
              style: _s(
                context,
                size: 13,
                weight: FontWeight.w600,
                color: l.amount == null ? t.muted : null,
              )),
        ],
      ),
    );
  }

  /// بند ٩ of 6-2-1-2-3 for the panel that asks for the most, against the bar
  /// line called on the card.
  Widget _topMesh(BuildContext context, AppTokens t) {
    final SlabTopMeshRequirement? worst = _governing();
    if (worst == null) {
      return Text(
        tr('No slab panel is designed, so clause 9 asks nothing of a mesh'),
        style: _s(context, size: 12, color: t.muted),
      );
    }
    final double? provided = (meshBarMm == null || meshSpacingMm == null)
        ? null
        : slabTopMeshProvidedMm2PerM(
            diameterMm: meshBarMm!,
            spacingMm: meshSpacingMm!,
          );
    final SlabTopMeshVerdict v =
        slabTopMeshVerdict(requirement: worst, providedMm2PerM: provided);
    return Text(
      v.lineEn,
      style: _s(
        context,
        size: 12,
        color: v.state == SlabTopMeshState.fails ? t.amber : t.muted,
      ),
    );
  }

  /// The panel that asks for the most mesh: the mesh is called once for the
  /// floor, so the verdict is against the bay that governs.
  SlabTopMeshRequirement? _governing() {
    SlabTopMeshRequirement? best;
    for (final SlabPanel p in design.panels.panels) {
      for (final SlabTopMeshRequirement? r in <SlabTopMeshRequirement?>[
        p.design.topMeshShort,
        p.design.topMeshLong,
      ]) {
        if (r == null || !r.applies) continue;
        if (best == null || r.requiredMm2PerM > best.requiredMm2PerM) best = r;
      }
    }
    return best;
  }
}
