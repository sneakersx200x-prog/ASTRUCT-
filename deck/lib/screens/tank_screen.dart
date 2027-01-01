import 'package:flutter/material.dart';

import '../engine/design/misc/water_section_engine.dart';
import '../engine/input/project/project.dart';
import '../engine/input/tools/concrete_strength.dart';
import '../engine/results/check.dart';
import '../painters/water_section_geometry.dart';
import '../painters/water_section_painter.dart';
import '../state/app_state.dart';
import '../l10n/l10n.dart';
import '../widgets/check_row.dart';
import '../widgets/section_card.dart';
import '../engine/input/tools/number_input.dart';

/// The water section, on one page: the inputs, the two checks of 4-3-2-7, and
/// what the code does and does not say about a tank.
///
/// The engine has worked the section since [waterSectionChecks] was written and
/// nothing showed it: the numbers were read only by a test. This page is the
/// reader. It computes nothing itself - f_ctr comes from [fctrNmm2], the
/// stresses from [waterSectionStresses], the checks from [waterSectionChecks] -
/// so a number on the screen and the number in the engine cannot disagree.
///
/// The classification is not this page's decision. Table (4-11) on printed
/// p.4-68 sorts elements by the exposure of their tension faces and its third
/// section names water tanks, and clause 4-3-2-7 on p.4-73 is written for
/// sections 3 and 4. The card prints that, and it prints the other half of the
/// truth in the same breath: the 2025 code has no chapter for a tank as a
/// structure, so the wall, the base and the water pressure are office practice
/// and the row says so instead of citing a clause.
class TankScreen extends StatefulWidget {
  const TankScreen({super.key});

  @override
  State<TankScreen> createState() => _TankScreenState();
}

class _TankScreenState extends State<TankScreen> {
  final Map<String, TextEditingController> _c = <String, TextEditingController>{
    'b': TextEditingController(text: '1000'),
    't': TextEditingController(text: '850'),
    'fcu': TextEditingController(text: '35'),
    'fy': TextEditingController(text: '420'),
    'm': TextEditingController(text: '280'),
    'n': TextEditingController(text: '160'),
    // Empty until the engineer types his steel: a ratio the app made up would
    // be printed as his.
    'rho': TextEditingController(),
  };

  /// The project module the seven numbers live in. They are the tank's, not the
  /// building's, but they are his inputs, so they are kept with the project.
  static const String _module = 'tank';

  /// The project this page last read its fields from. The identity, not a
  /// flag: a page opened before the project exists has to load when it arrives,
  /// and a page whose project is replaced has to load the new one.
  Project? _loadedFor;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The numbers are the project's. Held in the controllers alone they were
    // gone the moment he left the page: it opened again on the app's
    // suggestions, and the section he had entered was not there.
    final Project? p0 = context.app.project;
    if (p0 == null || identical(_loadedFor, p0)) return;
    _loadedFor = p0;
    final Project? p = context.app.project;
    if (p == null) return;
    for (final String k in _c.keys) {
      final double? v = p.maybeNumber(_module, k);
      if (v != null) _c[k]!.text = _text(v);
    }
  }

  static String _text(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v';

  /// One field, written into the open project through the app's one store. An
  /// emptied field is cleared, not read as zero.
  void _persist(String key, String raw) {
    final double? v = parseFieldNumber(raw.trim().replaceAll(',', '.'));
    context.app.writeValue(_module, key, v);
  }

  @override
  void dispose() {
    for (final TextEditingController c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  double? _v(String k) {
    final String t = _c[k]!.text.trim();
    if (t.isEmpty) return null;
    return parseFieldNumber(t.replaceAll(',', '.'));
  }

  @override
  Widget build(BuildContext context) {
    final double b = _v('b') ?? 0;
    final double t = _v('t') ?? 0;
    final double? fcu = _v('fcu');
    final double? fy = _v('fy');
    final double? m = _v('m');
    final double? n = _v('n');
    final double? rho = _v('rho');

    final double? fctr = (fcu == null || fy == null || fcu <= 0)
        ? null
        : fctrNmm2(fcu: fcu, fy: fy);
    final ({double axial, double bending})? s = (m == null || n == null || b <= 0 || t <= 0)
        ? null
        : waterSectionStresses(bMm: b, tMm: t, axialKn: n, momentKnm: m);

    final List<Check>? checks = (fctr == null || s == null)
        ? null
        : waterSectionChecks(
            fctrNPerMm2: fctr,
            axialStressNPerMm2: s.axial,
            bendingStressNPerMm2: s.bending,
            tMm: t,
            providedSteelRatioPercent: rho,
          );

    return Material(
      type: MaterialType.transparency,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          SectionCard(
            title: tr('THE SECTION'),
            subtitle: tr('A 1 m strip: b is the strip, t the wall'),
            child: Column(
              children: <Widget>[
                for (final List<String> row in <List<String>>[
                  <String>['b', 't'],
                  <String>['fcu', 'fy'],
                  <String>['m', 'n'],
                  <String>['rho'],
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: <Widget>[
                        for (final String k in row)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(right: 12),
                              child: TextField(
                                key: ValueKey<String>('tank-$k'),
                                controller: _c[k],
                                keyboardType: const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                decoration: InputDecoration(
                                  labelText: tr(_label(k)),
                                  isDense: true,
                                ),
                                onChanged: (String v) {
                                  setState(() {});
                                  _persist(k, v);
                                },
                              ),
                            ),
                          ),
                        if (row.length == 1) const Spacer(),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SectionCard(
            title: tr('CHECKS'),
            subtitle: checks == null
                ? tr('Not computed: a field above is empty')
                : null,
            child: checks == null
                ? const SizedBox.shrink()
                : Column(
                    children: <Widget>[
                      for (final Check c in checks) _checkRow(c, s!, fctr!, t),
                    ],
                  ),
          ),
          const SizedBox(height: 16),
          if (checks != null && fctr != null && s != null)
            SectionCard(
              title: tr('DRAWING'),
              subtitle: tr('A section, not an elevation: the strip b x t'),
              child: SizedBox(
                height: 240,
                child: CustomPaint(
                  size: Size.infinite,
                  painter: WaterSectionPainter(
                    g: WaterSectionGeometry(
                      bMm: b,
                      tMm: t,
                      axialStress: s.axial,
                      bendingStress: s.bending,
                      limitStress: checks[0].limit ?? 0,
                      rhoMinPercent: checks[1].limit ?? 0,
                    ),
                    t: context.tokens,
                  ),
                ),
              ),
            ),
          const SizedBox(height: 16),
          SectionCard(
            title: tr('CLASSIFICATION'),
            child: Column(
              children: <Widget>[
                for (final WaterCardRow r in waterTankClassificationRows())
                  _cardRow(r),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// One row of the engine's own card type, read here rather than rebuilt.
  Widget _cardRow(WaterCardRow r) {
    final double? n = r.value;
    final String value = n == null
        ? ''
        : (r.unit.isEmpty
              ? n.toStringAsFixed(0)
              : '${n.toStringAsFixed(2)} ${r.unit}');
    return CheckRow(
      name: tr(r.labelKey),
      value: r.verdict == null ? value : '',
      verdict: r.verdict?.label() ?? '',
      note: r.noteKey == null ? r.source.label : '${tr(r.noteKey!)} - ${r.source.label}',
    );
  }

  /// A check from the engine, printed as the demand against its limit.
  Widget _checkRow(Check c, ({double axial, double bending}) s, double fctr, double t) {
    final double? v = c.value;
    final double? lim = c.limit;
    final String value = (v == null || lim == null)
        ? ''
        : '${v.toStringAsFixed(2)} / ${lim.toStringAsFixed(2)} ${c.unit}';
    return CheckRow(
      name: tr(c.nameKey),
      value: value,
      verdict: c.verdict.label(),
      note: trKey(c.noteEn),
    );
  }

  String _label(String k) => switch (k) {
    'b' => 'Strip width b (mm)',
    't' => 'Wall thickness t (mm)',
    'fcu' => 'fcu (MPa)',
    'fy' => 'fy (MPa)',
    'm' => 'Moment M_w (kN.m)',
    'n' => 'Axial force N_w (kN)',
    _ => 'Provided steel ratio (%)',
  };
}
