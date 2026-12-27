import 'package:flutter/material.dart';

import '../engine/design/foundation/pile_cap_engine.dart';
import '../l10n/l10n.dart';
import '../engine/input/tools/crack_width.dart';
import '../widgets/section_card.dart';

/// The pile cap, on one page: what it is, what it was given, and the checks it
/// earns.
///
/// The engine has designed caps for a long time and nothing showed them: the
/// result was read only by the quantity board, so a crack width that changed a
/// cap's steel by forty per cent had no reader. This page is the reader. It does
/// not compute anything: every number is a [CapCheck] from [designPileCap], and
/// a check the engine did not compute is printed with the sentence that says
/// why.
/// The engine's own default for the exposure limit, read from it rather than
/// copied: a screen that invents 0.2 would disagree the day the engine changes.
final double _defaultExposureWmaxMm = PileCapInput().exposureWmaxMm;

class PileCapScreen extends StatefulWidget {
  const PileCapScreen({super.key, this.initial});

  /// Given in a test, built from the fields otherwise.
  final PileCapInput? initial;

  @override
  State<PileCapScreen> createState() => _PileCapScreenState();
}

class _PileCapScreenState extends State<PileCapScreen> {
  String _ar(String en) => translations[en] ?? en;

  late final Map<String, TextEditingController> _c = {
    'length': TextEditingController(text: '5200'),
    'width': TextEditingController(text: '5200'),
    'thickness': TextEditingController(text: '1500'),
    'cover': TextEditingController(text: '75'),
    'column': TextEditingController(text: '600'),
    'pu': TextEditingController(text: '6000'),
    'pileDia': TextEditingController(text: '600'),
    'pileCount': TextEditingController(text: '9'),
    'pileCapacity': TextEditingController(text: '1500'),
    'bottomBar': TextEditingController(text: '20'),
    'fcu': TextEditingController(text: '30'),
    'fy': TextEditingController(text: '420'),
    'aggregate': TextEditingController(text: '20'),
  };

  /// The exposure section of table 4-11, or null when nobody has chosen one.
  /// The app does not choose it: a limit picked for the engineer is a number he
  /// did not set, and the crack row would then read as his.
  double? _exposure;

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  double? _v(String k) {
    final t = _c[k]!.text.trim();
    if (t.isEmpty) return null;
    return double.tryParse(t);
  }

  PileCapInput get _input {
    if (widget.initial != null) return widget.initial!;
    return PileCapInput(
      lengthMm: _v('length') ?? 0,
      widthMm: _v('width') ?? 0,
      thicknessMm: _v('thickness') ?? 0,
      coverMm: _v('cover') ?? 0,
      columnXMm: _v('column') ?? 0,
      columnYMm: _v('column') ?? 0,
      puKn: _v('pu') ?? 0,
      pileDiameterMm: _v('pileDia') ?? 0,
      pileCount: (_v('pileCount') ?? 0).round(),
      pileCapacityKn: _v('pileCapacity') ?? 0,
      bottomBarMm: _v('bottomBar') ?? 0,
      fcu: _v('fcu'),
      fy: _v('fy'),
      maxAggregateMm: _v('aggregate'),
      exposureWmaxMm: _exposure ?? _defaultExposureWmaxMm,
    );
  }

  @override
  Widget build(BuildContext context) {
    final input = _input;
    final result = designPileCap(input);

    // Material, so the page renders on its own as well as inside the shell's
    // Scaffold: a screen that only works in one parent cannot be photographed
    // or tested without that parent.
    return Material(
      type: MaterialType.transparency,
      child: ListView(
        padding: const EdgeInsets.all(16),
      children: [
        SectionCard(
          title: _ar('THE CAP'),
          subtitle: _ar('Every field is the engineer\'s: the app suggests none'),
          child: Column(
            children: [
              for (final row in [
                ['length', 'width'],
                ['thickness', 'cover'],
                ['column', 'pu'],
                ['pileDia', 'pileCount'],
                ['pileCapacity', 'bottomBar'],
                ['fcu', 'fy'],
                ['aggregate'],
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      for (final k in row)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(right: 12),
                            child: TextField(
                              controller: _c[k],
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                labelText: _ar(_label(k)),
                                isDense: true,
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                        ),
                      if (row.length == 1) const Spacer(),
                    ],
                  ),
                ),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<double?>(
                      initialValue: _exposure,
                      // The field is inside an Expanded, but the dropdown lays
                      // its own row out at intrinsic width: the selected label
                      // plus the arrow. On a 360 wide phone the Arabic label
                      // 'مقطع التعرض · 1.00 mm' is wider than the slot and the
                      // inner row overflows by 32 px - content the user cannot
                      // see. isExpanded makes that row take the width it is
                      // given instead of the width it wants.
                      isExpanded: true,
                      isDense: true,
                      decoration: InputDecoration(
                        labelText: _ar('Exposure section'),
                        isDense: true,
                      ),
                      items: [
                        DropdownMenuItem<double?>(
                          value: null,
                          child: Text(_ar('Not set')),
                        ),
                        for (final s in ExposureSection.values)
                          DropdownMenuItem<double?>(
                            value: s.wMaxMm,
                            child: Text(
                              '${_ar('Section')} ${s.number} \u00b7 '
                              '${s.wMaxMm.toStringAsFixed(2)} mm',
                            ),
                          ),
                      ],
                      onChanged: (v) => setState(() => _exposure = v),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (result == null)
          SectionCard(
            title: _ar('CHECKS'),
            child: Text(
              '${_ar('No design: ')}${input.missing.join(', ')}',
            ),
          )
        else
          SectionCard(
            title: _ar('CHECKS'),
            subtitle: result.overall,
            child: Column(
              children: [
                for (final c in result.checks) _row(c),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _label(String k) => switch (k) {
    'length' => 'Length L (mm)',
    'width' => 'Width B (mm)',
    'thickness' => 'Thickness (mm)',
    'cover' => 'Cover (mm)',
    'column' => 'Column (mm)',
    'pu' => 'Axial load Pu (kN)',
    'pileDia' => 'Pile diameter (mm)',
    'pileCount' => 'Piles',
    'pileCapacity' => 'Pile capacity (kN)',
    'bottomBar' => 'Bottom bar (mm)',
    'fcu' => 'fcu (MPa)',
    'fy' => 'fy (MPa)',
    _ => 'Aggregate (mm)',
  };

  Widget _row(CapCheck c) {
    final demand = c.demand;
    final capacity = c.capacity;
    final value = demand == null
        ? '\u2014'
        : '${demand.toStringAsFixed(1)}'
              '${capacity == null ? '' : ' / ${capacity.toStringAsFixed(1)}'}'
              ' ${c.unit}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Three pieces on one line: the name, the number, the verdict. The
          // name was flexible and the other two were not, so on a 360 wide
          // phone the fixed pair asked for more than the row had and the row
          // overflowed by 94 px - the verdict was off the screen. Each piece
          // now takes a share and wraps inside it. No ellipsis: a verdict cut
          // to 'OVER...' is the same failure in a tidier shape, and the point
          // of the fix is that nothing is hidden.
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // The engine's own word: it went through tr() already, so a
              // second lookup would be the screen translating a translation.
              Expanded(flex: 3, child: Text(c.name)),
              const SizedBox(width: 8),
              Flexible(
                flex: 2,
                child: Text(
                  value,
                  textAlign: TextAlign.end,
                  style: const TextStyle(fontFeatures: [
                    FontFeature.tabularFigures(),
                  ]),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                flex: 2,
                child: Text(_verdict(c.verdict), textAlign: TextAlign.end),
              ),
            ],
          ),
          if (c.note != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                c.note!,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
        ],
      ),
    );
  }

  String _verdict(CapVerdict v) => switch (v) {
    CapVerdict.withinLimit => _ar('WITHIN LIMIT'),
    CapVerdict.overLimit => _ar('OVER LIMIT'),
    CapVerdict.notComputed => _ar('NOT COMPUTED'),
    CapVerdict.notApplicable => _ar('NOT APPLICABLE'),
  };
}
