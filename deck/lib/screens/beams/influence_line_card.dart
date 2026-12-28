// خطوط التأثير والمظاريف: the analysis module, on a page.
//
// `analysis/` carried the solver, the ready shapes, the envelope and the
// closed-form check, and nothing in lib/ asked for any of them. What a reader
// gets here is the question the envelope answers: for a beam of this shape and
// this load, how big can the moment and the shear get at each section when the
// live part of the load is somewhere else.
//
// Three things are shown, and each is the engine's own answer:
//   * the envelope per member, over every load case the engine builds;
//   * the closed-form answer for the same shape, when a formula covers it - and
//     a sentence, not a number, when none does;
//   * whether the two agree, which is the engine checking itself in front of
//     the reader.
//
// Nothing is computed here: the card builds the shape and the load from the
// fields and asks the module.
import 'package:flutter/material.dart';

import '../../engine/design/analysis/closed_form.dart';
import '../../engine/design/analysis/line_envelope.dart';
import '../../engine/design/analysis/line_shapes.dart';
import '../../engine/design/analysis/line_solver.dart';
import '../../l10n/l10n.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/engine_card.dart';
import '../../widgets/section_card.dart';
import '../../state/app_state.dart';

class InfluenceLineCard extends StatefulWidget {
  const InfluenceLineCard({super.key});

  @override
  State<InfluenceLineCard> createState() => _InfluenceLineCardState();
}

class _InfluenceLineCardState extends State<InfluenceLineCard> {
  LineShapeKind _kind = LineShapeKind.simple;
  LoadKind _loadKind = LoadKind.uniform;
  final EngineField _span = EngineField('il_span', 'Span', 'm', '6');
  final EngineField _load = EngineField('il_load', 'Load', 'kN');
  final EngineField _at = EngineField('il_at', 'Load position', 'm', '0');

  bool _ran = false;

  @override
  void dispose() {
    _span.c.dispose();
    _load.c.dispose();
    _at.c.dispose();
    super.dispose();
  }

  static String _shapeLabel(LineShapeKind k) => switch (k) {
    LineShapeKind.simple => 'بسيطة',
    LineShapeKind.cantilever => 'كابولي',
    LineShapeKind.propped => 'مستندة',
    LineShapeKind.fixedFixed => 'مثبتة الطرفين',
    LineShapeKind.overhang => 'ببروز',
    LineShapeKind.continuous2 => 'مستمرة — بحرين',
    LineShapeKind.continuous3 => 'مستمرة — تلاتة',
    LineShapeKind.truss => 'جمالون',
  };

  static String _loadLabel(LoadKind k) => switch (k) {
    LoadKind.point => 'حمل مركّز',
    LoadKind.uniform => 'حمل منتظم',
    LoadKind.partial => 'منتظم جزئي',
    LoadKind.moment => 'عزم',
  };

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final double? span = _span.value;
    final double? loadKN = _load.value;

    LineEnvelope? env;
    ClosedFormCheck? check;
    String? refusal;
    if (_ran) {
      if (span == null || span <= 0) {
        refusal = tr('the span is not entered, and every shape is built on it');
      } else if (loadKN == null) {
        refusal = tr('the load is not entered: an envelope of no load is a '
            'straight line, not an answer');
      } else {
        final LineShape shape = buildShape(_kind, spanM: span);
        final ShapeLoad load = ShapeLoad(
          kind: _loadKind,
          kN: loadKN,
          atM: _at.value ?? 0,
        );
        env = envelopeOf(shape, load);
        check = closedFormCheck(shape, load, solveLineModel(shape.model));
      }
    }

    return SectionCard(
      title: tr('Influence lines and envelopes'),
      subtitle: tr('the engine\'s own envelope, and its check against the formula'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(tr('Shape'), style: ts(context, size: 13)),
                ),
                DropdownButton<LineShapeKind>(
                  key: const ValueKey<String>('il_shape'),
                  value: _kind,
                  items: <DropdownMenuItem<LineShapeKind>>[
                    for (final LineShapeKind k in LineShapeKind.values)
                      DropdownMenuItem<LineShapeKind>(
                        value: k,
                        child: Text(_shapeLabel(k), style: ts(context, size: 12)),
                      ),
                  ],
                  onChanged: (LineShapeKind? v) =>
                      setState(() => _kind = v ?? _kind),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(tr('Load kind'), style: ts(context, size: 13)),
                ),
                DropdownButton<LoadKind>(
                  key: const ValueKey<String>('il_loadkind'),
                  value: _loadKind,
                  items: <DropdownMenuItem<LoadKind>>[
                    for (final LoadKind k in LoadKind.values)
                      DropdownMenuItem<LoadKind>(
                        value: k,
                        child: Text(_loadLabel(k), style: ts(context, size: 12)),
                      ),
                  ],
                  onChanged: (LoadKind? v) =>
                      setState(() => _loadKind = v ?? _loadKind),
                ),
              ],
            ),
          ),
          engineFieldRow(context, t, _span, onChanged: () => setState(() {})),
          engineFieldRow(context, t, _load, onChanged: () => setState(() {})),
          engineFieldRow(context, t, _at, onChanged: () => setState(() {})),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              const Spacer(),
              TextButton(
                key: const ValueKey<String>('il_run'),
                onPressed: () => setState(() => _ran = true),
                child: Text(tr('Build the envelope')),
              ),
            ],
          ),
          if (!_ran)
            Text(
              tr('Not built yet: press to run the analysis'),
              style: ts(context, size: 12.5, color: t.muted),
            )
          else if (refusal != null)
            Text(refusal, style: ts(context, size: 12.5, color: t.amber))
          else if (env != null) ...<Widget>[
            engineLine(
              context,
              t,
              'Load cases in the envelope',
              '${env.caseCount}',
            ),
            for (final MemberEnvelope m in env.members)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '${tr('Member')} ${m.member}',
                      style: ts(context, size: 12, weight: FontWeight.w600),
                    ),
                    Text(
                      'M ${m.minM.toStringAsFixed(1)} … '
                      '${m.maxM.toStringAsFixed(1)} kN·m · '
                      'Q ${m.minQ.toStringAsFixed(1)} … '
                      '${m.maxQ.toStringAsFixed(1)} kN',
                      style: ts(context, size: 11.5),
                    ),
                  ],
                ),
              ),
            const Divider(height: 20),
            if (check == null)
              Text(
                tr('No closed form covers this shape and this load: the engine '
                   'answer stands alone, and nothing is filled in from another '
                   'case'),
                style: ts(context, size: 11.5, color: t.muted),
              )
            else ...<Widget>[
              engineLine(context, t, 'Closed form', check.expression),
              engineLine(
                context,
                t,
                'Largest difference',
                check.maxDifference.toStringAsExponential(2),
              ),
              engineLine(
                context,
                t,
                'The two agree',
                check.agrees ? tr('yes') : tr('no'),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
