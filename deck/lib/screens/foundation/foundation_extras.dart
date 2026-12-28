// Two foundation elements that are not a pad under one column of this building:
// the combined footing of two columns, and the pad under a single fence post.
//
// Both are calculations of their own and say so on their face, the way the
// circular column card does. The building's own footings are the rows of
// `footings_screen`; these two carry their own inputs because the model holds
// neither element, and a project key for one would promise a member the model
// cannot carry.
//
// The combined footing is `combined_footing_engine`, whole: the geometry and
// the centroid, the pressure, the rigidity gate of 6-7-3-2 that decides whether
// a linear pressure may be used at all, and the ultimate pressure.
//
// The fence post's pad is `fence_pad_engine`: the pressure under the pad on
// service loads, whether the resultant leaves the kern, and the plain-concrete
// layer that carries no clause.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../engine/design/foundation/combined_footing_engine.dart';
import '../../engine/design/foundation/fence_pad_engine.dart';
import '../../engine/results/check.dart';
import '../../l10n/l10n.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/section_card.dart';

/// A number the engineer types, and the row it sits on.
class _Field {
  _Field(this.key, this.label, this.unit, [this.initial = '']);

  final String key;
  final String label;
  final String unit;
  final String initial;
  late final TextEditingController c = TextEditingController(text: initial);

  double? get value =>
      double.tryParse(c.text.trim().replaceAll(',', '.'));
}

Widget _fieldRow(
  BuildContext context,
  AppTokens t,
  _Field f, {
  required VoidCallback onChanged,
}) =>
    Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: <Widget>[
          Expanded(child: Text(tr(f.label), style: ts(context, size: 13))),
          SizedBox(
            width: 90,
            child: TextField(
              key: ValueKey<String>(f.key),
              controller: f.c,
              textAlign: TextAlign.center,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\-]')),
              ],
              style: ts(context, size: 13.5, weight: FontWeight.w600),
              decoration: const InputDecoration(isDense: true),
              onChanged: (String _) => onChanged(),
            ),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 46,
            child: Text(f.unit, style: ts(context, size: 10.5, color: t.muted)),
          ),
        ],
      ),
    );

/// One line of the engine's output: the name it gives the number, and the
/// number with its unit.
Widget _line(
  BuildContext context,
  AppTokens t,
  String label,
  String value,
) =>
    Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(child: Text(tr(label), style: ts(context, size: 12.5))),
          const SizedBox(width: 10),
          Text(
            value,
            style: ts(context, size: 13, weight: FontWeight.w700),
          ),
        ],
      ),
    );

/// A row the engine built as a `Check`: its own mark, its own number, its own
/// limit, and its own sentence when it has one.
Widget _checkRow(BuildContext context, AppTokens t, Check c) {
  final String value = c.valueText.isNotEmpty
      ? c.valueText
      : (c.value == null
          ? tr('not computed')
          : '${c.value!.toStringAsFixed(2)}${c.unit.isEmpty ? '' : ' ${c.unit}'}');
  final String limit = c.limitText.isNotEmpty
      ? c.limitText
      : (c.limit == null
          ? ''
          : ' / ${c.limit!.toStringAsFixed(2)}${c.unit.isEmpty ? '' : ' ${c.unit}'}');
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(
              width: 16,
              child: Text(
                c.verdict.mark,
                style: ts(
                  context,
                  size: 13,
                  weight: FontWeight.w700,
                  color: c.verdict.isFailure ? t.fail : t.muted,
                ),
              ),
            ),
            Expanded(
              child: Text(tr(c.nameKey), style: ts(context, size: 12.5)),
            ),
            const SizedBox(width: 10),
            Text(
              '$value$limit',
              style: ts(context, size: 12.5, weight: FontWeight.w700),
            ),
          ],
        ),
        if (c.note().isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(left: 16, top: 2),
            child: Text(
              tr(c.note()),
              style: ts(context, size: 10.5, color: t.faint),
            ),
          ),
      ],
    ),
  );
}

/// Two columns on one base, with the strap beam when he asks for one.
class CombinedFootingCard extends StatefulWidget {
  const CombinedFootingCard({super.key});

  @override
  State<CombinedFootingCard> createState() => _CombinedFootingCardState();
}

class _CombinedFootingCardState extends State<CombinedFootingCard> {
  final List<_Field> _fields = <_Field>[
    _Field('cf_p1', 'Load on column 1', 'kN', '1500'),
    _Field('cf_p2', 'Load on column 2', 'kN', '1500'),
    _Field('cf_spacing', 'Spacing between the columns', 'mm', '5000'),
    _Field('cf_width', 'Width of the base', 'mm', '2000'),
    _Field('cf_thickness', 'Depth of the base', 'mm', '800'),
    _Field('cf_qall', 'Allowable bearing pressure', 'kN/m2'),
    _Field('cf_fcu', 'Concrete grade f_cu', 'N/mm2'),
    _Field('cf_fy', 'Steel grade f_y', 'N/mm2'),
  ];

  @override
  void dispose() {
    for (final _Field f in _fields) {
      f.c.dispose();
    }
    super.dispose();
  }

  CombinedFootingInput get _input {
    double? at(String key) => _fields.firstWhere((_Field f) => f.key == key).value;
    return CombinedFootingInput(
      p1Kn: at('cf_p1') ?? 0,
      p2Kn: at('cf_p2') ?? 0,
      spacingMm: at('cf_spacing') ?? 0,
      widthMm: at('cf_width') ?? 2000,
      thicknessMm: at('cf_thickness') ?? 800,
      qAllKnm2: at('cf_qall'),
      fcu: at('cf_fcu'),
      fy: at('cf_fy'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final CombinedFootingInput input = _input;
    final CombinedFootingDesign? d = CombinedFootingDesign.tryFrom(input);
    return SectionCard(
      title: tr('Combined footing'),
      subtitle: tr('two columns on one base, a calculation of its own'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final _Field f in _fields)
            _fieldRow(context, t, f, onChanged: () => setState(() {})),
          const SizedBox(height: 8),
          if (d == null)
            Text(
              tr('not computed') +
                  ': ' +
                  input.missing.map((String m) => tr(m)).join(', '),
              style: ts(context, size: 12, color: t.amber),
            )
          else ...<Widget>[
            _line(
              context,
              t,
              'The base',
              '${d.lengthMm.toStringAsFixed(0)} × ${d.i.widthMm.toStringAsFixed(0)} × '
                  '${d.i.thicknessMm.toStringAsFixed(0)} mm',
            ),
            _line(
              context,
              t,
              'Area required from the soil',
              '${d.requiredAreaM2.toStringAsFixed(2)} m2',
            ),
            _line(
              context,
              t,
              'Resultant of the two loads, from column 1',
              '${d.resultantFromC1Mm.toStringAsFixed(0)} mm',
            ),
            _line(
              context,
              t,
              'Centroid of the base, from column 1',
              '${d.centroidFromC1Mm.toStringAsFixed(0)} mm',
            ),
            _line(
              context,
              t,
              'Eccentricity',
              '${d.eccentricityMm.toStringAsFixed(0)} mm',
            ),
            _line(
              context,
              t,
              'Pressure on the soil',
              '${d.qMaxKnm2.toStringAsFixed(1)} / '
                  '${d.qMinKnm2.toStringAsFixed(1)} kN/m2',
            ),
            _line(
              context,
              t,
              'Against the allowable',
              '${(d.utilisation * 100).toStringAsFixed(1)} %',
            ),
            _line(
              context,
              t,
              'Relative stiffness K_r',
              d.relativeStiffnessKr.toStringAsFixed(4),
            ),
            _line(
              context,
              t,
              'The footing is treated as',
              d.rigid ? tr('rigid, linear pressure') : tr('flexible'),
            ),
            _line(
              context,
              t,
              'Ultimate pressure',
              '${d.quMaxKnm2.toStringAsFixed(1)} / '
                  '${d.quMinKnm2.toStringAsFixed(1)} kN/m2',
            ),
            _line(
              context,
              t,
              'Strip load along the base',
              '${d.stripLoadKnm.toStringAsFixed(1)} kN/m',
            ),
            _line(
              context,
              t,
              'One-way shear, longitudinal',
              '${d.shearRatioLongitudinal.toStringAsFixed(3)}',
            ),
            _line(
              context,
              t,
              'Punching at the columns',
              '${d.punchingRatio.toStringAsFixed(3)}',
            ),
            _line(
              context,
              t,
              'Steel along the length',
              '${d.barsLongitudinal} × ${input.bottomBarMm.toStringAsFixed(0)} mm '
                  'at ${d.barSpacingMm.toStringAsFixed(0)} mm',
            ),
          ],
        ],
      ),
    );
  }
}

/// One post's pad: the pressure under it and the plain-concrete layer.
class FencePadCard extends StatefulWidget {
  const FencePadCard({super.key});

  @override
  State<FencePadCard> createState() => _FencePadCardState();
}

class _FencePadCardState extends State<FencePadCard> {
  final List<_Field> _fields = <_Field>[
    _Field('fp_n', 'Vertical load on the post', 'kN', '12'),
    _Field('fp_m', 'Moment at the base', 'kNm', '9'),
    _Field('fp_b', 'Width of the pad', 'm', '0.8'),
    _Field('fp_l', 'Length of the pad', 'm', '0.8'),
    _Field('fp_qall', 'Allowable bearing pressure', 'kPa'),
    _Field('fp_ext', 'Plain-concrete extension each side', 'mm', '150'),
    _Field('fp_t', 'Plain-concrete thickness', 'mm', '200'),
  ];

  @override
  void dispose() {
    for (final _Field f in _fields) {
      f.c.dispose();
    }
    super.dispose();
  }

  double? _at(String key) =>
      _fields.firstWhere((_Field f) => f.key == key).value;

  /// The pad's own numbers, and the comparison only when there is an allowable
  /// pressure to compare with.
  Widget _padBody(
    BuildContext context,
    AppTokens t,
    FencePadPressure pad,
    List<Check> checks,
  ) {
    if (checks.isNotEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final Check c in checks) _checkRow(context, t, c),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _line(
          context,
          t,
          'Pressure on the soil',
          '${pad.qMaxKPa.toStringAsFixed(1)} / '
              '${pad.qMinKPa.toStringAsFixed(1)} kPa',
        ),
        _line(
          context,
          t,
          'Eccentricity',
          '${pad.eccentricityM.toStringAsFixed(2)} m',
        ),
        _line(
          context,
          t,
          'The pad bears on its whole area',
          pad.liftsOff
              ? '${pad.minimumLengthNoTensionM.toStringAsFixed(2)} m'
              : tr('within'),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            tr('the allowable bearing pressure from the soil report'),
            style: ts(context, size: 11, color: t.amber),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final double? n = _at('fp_n');
    final double? m = _at('fp_m');
    final double? b = _at('fp_b');
    final double? l = _at('fp_l');
    final double? qAll = _at('fp_qall');
    final double? ext = _at('fp_ext');
    final double? pt = _at('fp_t');

    // The pressure rows need the pad and the load; the comparison needs the
    // report's pressure as well. Without it the pad's own numbers are still
    // printed and nothing is compared: a NaN handed to the comparison would
    // read as a failure, and a missing allowable pressure is not a failure of
    // the soil.
    final FencePadPressure? pad =
        (n == null || m == null || b == null || l == null)
            ? null
            : fencePadPressure(nwKN: n, mwKNm: m, widthM: b, lengthM: l);
    final List<Check> checks = (pad == null || qAll == null)
        ? const <Check>[]
        : fencePadChecks(
            nwKN: n!,
            mwKNm: m!,
            widthM: b!,
            lengthM: l!,
            qAllKPa: qAll,
            pcExtensionMm: ext,
            pcThicknessMm: pt,
          );
    final ({double widthM, double lengthM, double thicknessMm})? layer =
        (b == null || l == null || ext == null || pt == null)
            ? null
            : plainConcreteLayer(
                padWidthM: b,
                padLengthM: l,
                extensionMm: ext,
                thicknessMm: pt,
              );

    return SectionCard(
      title: tr('A pad under one fence post'),
      subtitle: tr('one post, a calculation of its own: this is not a fence'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final _Field f in _fields)
            _fieldRow(context, t, f, onChanged: () => setState(() {})),
          const SizedBox(height: 8),
          if (pad == null)
            Text(
              tr('a field the calculation needs is empty'),
              style: ts(context, size: 12, color: t.amber),
            )
          else
            _padBody(context, t, pad, checks),
          if (layer != null) ...<Widget>[
            const SizedBox(height: 6),
            _line(
              context,
              t,
              'The plain-concrete layer',
              '${(layer.widthM * 1000).toStringAsFixed(0)} × '
                  '${(layer.lengthM * 1000).toStringAsFixed(0)} × '
                  '${layer.thicknessMm.toStringAsFixed(0)} mm',
            ),
          ],
        ],
      ),
    );
  }
}
