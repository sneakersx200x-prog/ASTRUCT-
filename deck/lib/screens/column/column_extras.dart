// Two column calculations that are not rows of the building's own table: a
// circular section, which the model cannot hold yet, and the biaxial
// cross-check of the rectangular groups the engine designed.
//
// The circular card is a what-if and says so on its face. The model has no
// circular column, so a project key for one would promise something the model
// cannot carry; the card takes its own inputs, designs with `circularColumnDesign`
// and prints the engine's checks. The day the model holds circular columns this
// becomes a row and the card goes.
//
// The biaxial card is the second opinion on the rectangular design: the engine's
// strain-compatibility walk against the moments it was given, per group.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../engine/design/column/circular_column.dart';
import '../../engine/design/column/column_biaxial_check.dart';
import '../../engine/design/column/column_engine.dart';
import '../../l10n/l10n.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/section_card.dart';
import '../../state/app_state.dart';

/// The circular section, as a calculation of its own.
class CircularColumnCard extends StatefulWidget {
  const CircularColumnCard({
    super.key,
    required this.fcu,
    required this.fy,
    required this.coverMm,
    required this.clearHeightMm,
    required this.puKn,
    required this.mxKnm,
    required this.myKnm,
    this.braced,
  });

  final double? fcu;
  final double? fy;
  final double coverMm;
  final double clearHeightMm;

  /// The first group's load and moments: what the engineer is looking at when
  /// he asks what a round column would take.
  final double puKn;
  final double mxKnm;
  final double myKnm;
  final bool? braced;

  @override
  State<CircularColumnCard> createState() => _CircularColumnCardState();
}

class _CircularColumnCardState extends State<CircularColumnCard> {
  late final TextEditingController _diameter =
      TextEditingController(text: '600');
  late final TextEditingController _bars = TextEditingController(text: '8');
  late final TextEditingController _barDia = TextEditingController(text: '16');
  late final TextEditingController _linkDia = TextEditingController(text: '8');
  late final TextEditingController _linkSpacing =
      TextEditingController(text: '200');
  late final TextEditingController _pu = TextEditingController();
  late final TextEditingController _mx = TextEditingController();
  late final TextEditingController _my = TextEditingController();

  @override
  void initState() {
    super.initState();
    _pu.text = widget.puKn.toStringAsFixed(0);
    _mx.text = widget.mxKnm.toStringAsFixed(1);
    _my.text = widget.myKnm.toStringAsFixed(1);
  }

  @override
  void dispose() {
    for (final TextEditingController c in <TextEditingController>[
      _diameter,
      _bars,
      _barDia,
      _linkDia,
      _linkSpacing,
      _pu,
      _mx,
      _my,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  double? _v(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(',', '.'));

  CircularColumnInput? get _input {
    final double? d = _v(_diameter);
    final int? bars = _v(_bars)?.round();
    final double? bar = _v(_barDia);
    final double? link = _v(_linkDia);
    final double? spacing = _v(_linkSpacing);
    final double? pu = _v(_pu);
    final double? mx = _v(_mx);
    final double? my = _v(_my);
    final double? fcu = widget.fcu;
    final double? fy = widget.fy;
    if (d == null || d <= 0 || bars == null || bar == null || link == null) {
      return null;
    }
    if (spacing == null || pu == null || mx == null || my == null) return null;
    if (fcu == null || fy == null) return null;
    return CircularColumnInput(
      diameterMm: d,
      clearHeightMm: widget.clearHeightMm,
      coverMm: widget.coverMm,
      barDiaMm: bar,
      linkDiaMm: link,
      bars: bars,
      linkSpacingMm: spacing,
      puKn: pu,
      mxKnm: mx,
      myKnm: my,
      fcu: fcu,
      fy: fy,
      braced: widget.braced,
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final CircularColumnInput? input = _input;
    final CircularColumnResult? result =
        input == null ? null : circularColumnDesign(input);
    return SectionCard(
      title: tr('Circular section'),
      subtitle: tr('a calculation of its own, not a column of this building'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final (TextEditingController c, String label, String unit)
              in <(TextEditingController, String, String)>[
            (_diameter, 'Diameter', 'mm'),
            (_bars, 'Bars', 'no.'),
            (_barDia, 'Bar diameter', 'mm'),
            (_linkDia, 'Link diameter', 'mm'),
            (_linkSpacing, 'Link spacing', 'mm'),
            (_pu, 'Axial load', 'kN'),
            (_mx, 'Moment Mx', 'kNm'),
            (_my, 'Moment My', 'kNm'),
          ])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: <Widget>[
                  Expanded(child: Text(tr(label), style: ts(context, size: 13))),
                  SizedBox(
                    width: 90,
                    child: TextField(
                      key: ValueKey<String>(label),
                      controller: c,
                      textAlign: TextAlign.center,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: <TextInputFormatter>[
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\-]')),
                      ],
                      style: ts(context, size: 13.5, weight: FontWeight.w600),
                      decoration: const InputDecoration(isDense: true),
                      onChanged: (String _) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 6),
                  SizedBox(
                    width: 34,
                    child: Text(unit, style: ts(context, size: 10.5, color: t.muted)),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          if (result == null)
            Text(
              tr('a field the calculation needs is empty, or the project has no grades'),
              style: ts(context, size: 12, color: t.amber),
            )
          else ...<Widget>[
            _line(
              context,
              t,
              tr('Moment demand'),
              '${result.demandKnm.toStringAsFixed(1)} kNm',
            ),
            _line(
              context,
              t,
              tr('Moment capacity'),
              result.capacityKnm == null
                  ? tr('not computed')
                  : '${result.capacityKnm!.toStringAsFixed(1)} kNm',
            ),
            _line(
              context,
              t,
              tr('Steel ratio'),
              '${(result.steelRatio * 100).toStringAsFixed(2)} %',
            ),
            for (final CircularCheck c in result.checks)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: Text(c.name, style: ts(context, size: 12)),
                    ),
                    Flexible(
                      child: Text(
                        c.value == null
                            ? tr('not computed')
                            : '${c.value!.toStringAsFixed(1)}'
                                '${c.limit == null ? '' : ' / ${c.limit!.toStringAsFixed(1)}'}',
                        style: ts(context, size: 12, weight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _line(BuildContext context, AppTokens t, String label, String value) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: <Widget>[
            Expanded(child: Text(label, style: ts(context, size: 13))),
            Flexible(
              child: Text(value, style: ts(context, size: 13, weight: FontWeight.w600)),
            ),
          ],
        ),
      );
}

/// The biaxial cross-check of the groups the engine designed: its own
/// strain-compatibility walk against the moments each group was given.
class BiaxialCard extends StatelessWidget {
  const BiaxialCard({
    super.key,
    required this.groups,
    required this.fcu,
    required this.fy,
    required this.coverMm,
  });

  final List<ColumnGroupResult> groups;
  final double? fcu;
  final double? fy;
  final double coverMm;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final double? fcuNow = fcu;
    final double? fyNow = fy;
    if (groups.isEmpty || fcuNow == null || fyNow == null) {
      return const SizedBox.shrink();
    }
    return SectionCard(
      title: tr('Biaxial cross-check'),
      subtitle: '${groups.length}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final ColumnGroupResult g in groups)
            Builder(
              builder: (BuildContext context) {
                final StrainCompatResult r = strainCompatCheck(
                  bMm: g.bMm,
                  hMm: g.hMm,
                  dPrimeMm: coverMm + g.stirrupDiaMm + g.barDiaMm / 2,
                  barsFaceB: g.barsPerFaceB,
                  barsFaceH: g.barsPerFaceH,
                  barDiaMm: g.barDiaMm,
                  fcu: fcuNow,
                  fy: fyNow,
                  puKN: g.puKN,
                  mEqXKNm: g.mEqXKNm,
                  mEqYKNm: g.mEqYKNm,
                );
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        flex: 3,
                        child: Text(g.code, style: ts(context, size: 12)),
                      ),
                      Expanded(
                        flex: 5,
                        child: Text(
                          r.valid
                              ? '${r.mCapXKNm.toStringAsFixed(0)} / '
                                  '${r.mCapYKNm.toStringAsFixed(0)} kNm'
                              : tr('not computed'),
                          style: ts(context, size: 12, weight: FontWeight.w600),
                        ),
                      ),
                      Expanded(
                        flex: 5,
                        child: Text(
                          r.valid ? tr('within') : r.note,
                          style: ts(
                            context,
                            size: 11,
                            color: r.valid ? t.green : t.rose,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
