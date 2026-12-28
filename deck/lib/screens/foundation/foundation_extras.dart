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

import '../../engine/design/foundation/combined_footing_engine.dart';
import '../../engine/design/foundation/fence_pad_engine.dart';
import '../../engine/input/project/project.dart';
import '../../engine/results/check.dart';
import '../../l10n/l10n.dart';
import '../../state/app_state.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/engine_card.dart';
import '../../widgets/section_card.dart';

/// Two columns on one base, with the strap beam when he asks for one.
class CombinedFootingCard extends StatefulWidget {
  const CombinedFootingCard({super.key});

  @override
  State<CombinedFootingCard> createState() => _CombinedFootingCardState();
}

class _CombinedFootingCardState extends State<CombinedFootingCard> {
  /// The two soil numbers are the site's, so they are the project's and not the
  /// card's: seeded from it on the way in, written back on every keystroke
  /// through the app's own save. A project that holds neither leaves them
  /// empty, and a footing without them is not a design.
  static const String _soilModule = 'soil';
  bool _seeded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_seeded) return;
    _seeded = true;
    final Project? p = context.app.project;
    if (p == null) return;
    for (final (String field, String key) in <(String, String)>[
      ('cf_esoil', 'eSoilKnm2'),
      ('cf_k', 'kSoilKnm3'),
    ]) {
      final double? v = p.maybeNumber(_soilModule, key);
      if (v == null) continue;
      final EngineField f = _fields.firstWhere((EngineField e) => e.key == field);
      if (f.c.text.isEmpty) {
        f.c.text = v.toStringAsFixed(v.abs() >= 100 ? 0 : 3);
      }
    }
  }

  /// Writes one of the two soil numbers into the open project, or clears it
  /// when the field is emptied. A cleared field is an input he withdrew.
  void _writeSoil(EngineField f) {
    final String? key = switch (f.key) {
      'cf_esoil' => 'eSoilKnm2',
      'cf_k' => 'kSoilKnm3',
      _ => null,
    };
    if (key == null) return;
    context.app.writeValue(_soilModule, key, f.value);
  }

  final List<EngineField> _fields = <EngineField>[
    EngineField('cf_p1', 'Load on column 1', 'kN', '1500'),
    EngineField('cf_p2', 'Load on column 2', 'kN', '1500'),
    EngineField('cf_spacing', 'Spacing between the columns', 'mm', '5000'),
    EngineField('cf_width', 'Width of the base', 'mm', '2000'),
    EngineField('cf_thickness', 'Depth of the base', 'mm', '800'),
    EngineField('cf_qall', 'Allowable bearing pressure', 'kN/m2'),
    EngineField('cf_esoil', 'Soil modulus E_soil from the report', 'kN/m2'),
    EngineField('cf_k', 'Winkler modulus K from the report', 'kN/m3'),
    EngineField('cf_fcu', 'Concrete grade f_cu', 'N/mm2'),
    EngineField('cf_fy', 'Steel grade f_y', 'N/mm2'),
  ];

  @override
  void dispose() {
    for (final EngineField f in _fields) {
      f.c.dispose();
    }
    super.dispose();
  }

  CombinedFootingInput get _input {
    double? at(String key) => _fields.firstWhere((EngineField f) => f.key == key).value;
    return CombinedFootingInput(
      p1Kn: at('cf_p1') ?? 0,
      p2Kn: at('cf_p2') ?? 0,
      spacingMm: at('cf_spacing') ?? 0,
      widthMm: at('cf_width') ?? 2000,
      thicknessMm: at('cf_thickness') ?? 800,
      qAllKnm2: at('cf_qall'),
      eSoilKnm2: at('cf_esoil'),
      kSoilKnm3: at('cf_k'),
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
          for (final EngineField f in _fields)
            engineFieldRow(
              context,
              t,
              f,
              onChanged: () {
                _writeSoil(f);
                setState(() {});
              },
            ),
          const SizedBox(height: 8),
          if (d == null)
            Text(
              tr('not computed') +
                  ': ' +
                  input.missing.map((String m) => tr(m)).join(', '),
              style: ts(context, size: 12, color: t.amber),
            )
          else ...<Widget>[
            engineLine(
              context,
              t,
              'The base',
              '${d.lengthMm.toStringAsFixed(0)} × ${d.i.widthMm.toStringAsFixed(0)} × '
                  '${d.i.thicknessMm.toStringAsFixed(0)} mm',
            ),
            engineLine(
              context,
              t,
              'Area required from the soil',
              '${d.requiredAreaM2.toStringAsFixed(2)} m2',
            ),
            engineLine(
              context,
              t,
              'Resultant of the two loads, from column 1',
              '${d.resultantFromC1Mm.toStringAsFixed(0)} mm',
            ),
            engineLine(
              context,
              t,
              'Centroid of the base, from column 1',
              '${d.centroidFromC1Mm.toStringAsFixed(0)} mm',
            ),
            engineLine(
              context,
              t,
              'Eccentricity',
              '${d.eccentricityMm.toStringAsFixed(0)} mm',
            ),
            engineLine(
              context,
              t,
              'Pressure on the soil',
              '${d.qMaxKnm2.toStringAsFixed(1)} / '
                  '${d.qMinKnm2.toStringAsFixed(1)} kN/m2',
            ),
            engineLine(
              context,
              t,
              'Against the allowable',
              '${(d.utilisation * 100).toStringAsFixed(1)} %',
            ),
            engineLine(
              context,
              t,
              'Relative stiffness K_r',
              d.relativeStiffnessKr.toStringAsFixed(4),
            ),
            engineLine(
              context,
              t,
              'The footing is treated as',
              d.rigid == null
                  ? '? ${tr('undecided')}'
                  : d.rigid!
                  ? tr('rigid, linear pressure')
                  : tr('flexible'),
            ),
            // The clause the verdict comes from, printed beside it: 0.50 is the
            // printed floor and either condition is enough, and the second one
            // needs an input the project does not hold.
            Padding(
              padding: const EdgeInsets.only(left: 2, bottom: 4),
              child: Text(
                tr(
                  d.rigid == null
                      ? 'cl 6-7-3-2-a: K_r 0.50 or more, or the spacing under 1.75/beta. The second condition needs the average spacing to the neighbouring columns in both directions, and the project does not hold it'
                      : 'cl 6-7-3-2-a: K_r 0.50 or more, or the spacing under 1.75/beta. Either condition is enough',
                ),
                style: ts(context, size: 10.5, color: t.faint),
              ),
            ),
            engineLine(
              context,
              t,
              'Ultimate pressure',
              '${d.quMaxKnm2.toStringAsFixed(1)} / '
                  '${d.quMinKnm2.toStringAsFixed(1)} kN/m2',
            ),
            engineLine(
              context,
              t,
              'Strip load along the base',
              '${d.stripLoadKnm.toStringAsFixed(1)} kN/m',
            ),
            engineLine(
              context,
              t,
              'One-way shear, longitudinal',
              '${d.shearRatioLongitudinal.toStringAsFixed(3)}',
            ),
            engineLine(
              context,
              t,
              'Punching at the columns',
              '${d.punchingRatio.toStringAsFixed(3)}',
            ),
            engineLine(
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
  final List<EngineField> _fields = <EngineField>[
    EngineField('fp_n', 'Vertical load on the post', 'kN', '12'),
    EngineField('fp_m', 'Moment at the base', 'kNm', '9'),
    EngineField('fp_b', 'Width of the pad', 'm', '0.8'),
    EngineField('fp_l', 'Length of the pad', 'm', '0.8'),
    EngineField('fp_qall', 'Allowable bearing pressure', 'kPa'),
    EngineField('fp_ext', 'Plain-concrete extension each side', 'mm', '150'),
    EngineField('fp_t', 'Plain-concrete thickness', 'mm', '200'),
  ];

  @override
  void dispose() {
    for (final EngineField f in _fields) {
      f.c.dispose();
    }
    super.dispose();
  }

  double? _at(String key) =>
      _fields.firstWhere((EngineField f) => f.key == key).value;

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
          for (final Check c in checks) engineCheckRow(context, t, c),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        engineLine(
          context,
          t,
          'Pressure on the soil',
          '${pad.qMaxKPa.toStringAsFixed(1)} / '
              '${pad.qMinKPa.toStringAsFixed(1)} kPa',
        ),
        engineLine(
          context,
          t,
          'Eccentricity',
          '${pad.eccentricityM.toStringAsFixed(2)} m',
        ),
        engineLine(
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
          for (final EngineField f in _fields)
            engineFieldRow(context, t, f, onChanged: () => setState(() {})),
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
            engineLine(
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
