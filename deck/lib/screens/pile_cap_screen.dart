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

  /// One number, alone: a value and its unit are one direction, so they are
  /// isolated from the Arabic around them and cannot reorder into a sentence.
  String _iso(String s) => '\u2068$s\u2069';

  /// A check on the page: the name, the number, and the verdict, three cells
  /// and not one line of prose. The row used to let the name expand to the
  /// value's edge, so on a wide page the number sat inside the Arabic title and
  /// read as part of it. Nothing here puts a number in a sentence.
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
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // [name]
              Expanded(flex: 6, child: Text(_iso(c.name))),
              const SizedBox(width: 16),
              // [value] in its own column, right-aligned against the name
              Expanded(
                flex: 4,
                child: Text(
                  _iso(value),
                  // A value is a number, a slash and a unit, and it reads left
                  // to right in every language. Left to the Arabic paragraph it
                  // printed capacity first and demand second - "15960.0 /
                  // 31810.0 kN.m" - which is a row read backwards.
                  textDirection: TextDirection.ltr,
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(width: 16),
              // [verdict] in a column of its own, so a pass and a failure start
              // at the same place down the page and the eye can run the column.
              SizedBox(
                width: 104,
                child: Text(
                  _iso(_verdict(c.verdict)),
                  textAlign: TextAlign.end,
                ),
              ),
            ],
          ),
          if (c.note != null)
            Padding(
              padding: const EdgeInsets.only(top: 4, right: 24, left: 24),
              child: Text(
                _iso(c.note!),
                textAlign: TextAlign.right,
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
