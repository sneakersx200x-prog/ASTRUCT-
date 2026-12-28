// التركيبات: the loads page's second half. The cases are typed here as axial
// totals, one per case type, and the combination engine does the rest.
//
// Why the cases are typed rather than taken from the frame: the contract in
// case_contract.dart says a case is a name, a type and a map of effects, and
// that mapping a producer's output onto a case is the caller's one line. The
// frame is a producer this page does not own; an engineer checking a section by
// hand has the four totals in front of him, and this card is where they go. The
// engine refuses on its own terms: an incomplete case, a case with no effect,
// two cases of one type with neither marked alternative, and a seismic case
// with no building use all come back as gates with their clause and page, not
// as a number.
import 'package:flutter/material.dart';

import '../../engine/design/loads/combination_engine.dart';
import '../../engine/input/project/seismic_inputs.dart' show BuildingUse;
import '../../l10n/l10n.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/engine_card.dart';
import '../../widgets/section_card.dart';
import '../../state/app_state.dart';

class CombinationsCard extends StatefulWidget {
  const CombinationsCard({super.key});

  @override
  State<CombinationsCard> createState() => _CombinationsCardState();
}

class _CombinationsCardState extends State<CombinationsCard> {
  final EngineField _dead = EngineField('cb_d', 'Dead, total N', 'kN');
  final EngineField _live = EngineField('cb_l', 'Live, total N', 'kN');
  final EngineField _wind = EngineField('cb_w', 'Wind, total N', 'kN');
  final EngineField _seismic = EngineField('cb_s', 'Earthquake, total N', 'kN');

  /// No default: alpha comes off this answer, and 0.25 on a hospital halves
  /// the live load in every seismic combination. Unanswered is unanswered.
  BuildingUse? _use;

  @override
  void dispose() {
    _dead.c.dispose();
    _live.c.dispose();
    _wind.c.dispose();
    _seismic.c.dispose();
    super.dispose();
  }

  static String _useLabel(BuildingUse u) => switch (u) {
    BuildingUse.residential => 'سكني (α = ٠٫٢٥)',
    BuildingUse.general => 'عام (α = ٠٫٥٠)',
    BuildingUse.longTerm => 'أحمال طويلة (α = ١٫٠٠)',
  };

  List<LoadCase> get _cases {
    final List<(LoadCaseType, double?)> typed = <(LoadCaseType, double?)>[
      (LoadCaseType.dead, _dead.value),
      (LoadCaseType.live, _live.value),
      (LoadCaseType.wind, _wind.value),
      (LoadCaseType.seismic, _seismic.value),
    ];
    return <LoadCase>[
      // A case with no value is not a zero the engineer entered: it is absent,
      // and the combinations that need it are not produced.
      for (final (LoadCaseType type, double? v) in typed)
        if (v != null)
          LoadCase(name: type.symbol, type: type, effects: <String, double>{'N': v}),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final List<LoadCase> cases = _cases;
    final CombinationReport? r = cases.isEmpty
        ? null
        : runCombinations(
            cases: cases,
            use: _use,
            deadTotalKN: _dead.value,
            liveTotalKN: _live.value,
          );

    return SectionCard(
      title: tr('The combinations'),
      subtitle: tr('cl 3-2-1-1 branch (b), equations (3-1) to (3-14)'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final EngineField f in <EngineField>[_dead, _live, _wind, _seismic])
            engineFieldRow(context, t, f, onChanged: () => setState(() {})),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    tr('Building use, for alpha'),
                    style: ts(context, size: 13),
                  ),
                ),
                DropdownButton<BuildingUse?>(
                  key: const ValueKey<String>('cb_use'),
                  value: _use,
                  hint: Text(tr('not entered'), style: ts(context, size: 12)),
                  items: <DropdownMenuItem<BuildingUse?>>[
                    for (final BuildingUse u in BuildingUse.values)
                      DropdownMenuItem<BuildingUse?>(
                        value: u,
                        child: Text(_useLabel(u), style: ts(context, size: 12)),
                      ),
                  ],
                  onChanged: (BuildingUse? v) => setState(() => _use = v),
                ),
              ],
            ),
          ),
          const Divider(height: 20),
          if (r == null)
            Text(
              tr('No combination: no case is entered yet'),
              style: ts(context, size: 12.5, color: t.muted),
            )
          else ...<Widget>[
            // The engine's refusals first: a gate is the reason a combination
            // is missing, and a list of combinations without it reads as if
            // nothing were missing.
            for (final CombinationGate g in r.gates)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  '${g.clause} · ${g.page} — ${g.message}',
                  style: ts(context, size: 11.5, color: t.fail),
                ),
              ),
            engineLine(
              context,
              t,
              'Combinations produced',
              '${r.results.length}',
            ),
            for (final MapEntry<String, CombinationValue> e in r.envelopeMax.entries)
              engineLine(
                context,
                t,
                'Largest ${e.key}',
                '${e.value.value.toStringAsFixed(1)} '
                    '${EffectKeys.units[e.key] ?? ''} — ${e.value.combinationId}',
              ),
            for (final MapEntry<String, CombinationValue> e in r.envelopeMin.entries)
              engineLine(
                context,
                t,
                'Smallest ${e.key}',
                '${e.value.value.toStringAsFixed(1)} '
                    '${EffectKeys.units[e.key] ?? ''} — ${e.value.combinationId}',
              ),
            const SizedBox(height: 6),
            for (final CombinationResult c in r.results)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    SizedBox(
                      width: 58,
                      child: Text(
                        c.combination.id,
                        style: ts(context, size: 11.5, color: t.muted),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        c.combination.label,
                        style: ts(context, size: 12),
                      ),
                    ),
                    Text(
                      c.values.entries
                          .map(
                            (MapEntry<String, double> v) =>
                                '${v.key} ${v.value.toStringAsFixed(1)}',
                          )
                          .join(' · '),
                      style: ts(context, size: 12, weight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            for (final String n in r.notes)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(n, style: ts(context, size: 11, color: t.faint)),
              ),
          ],
        ],
      ),
    );
  }
}
