// The loads screen: the eight numbers the areal chain takes, and what they come
// to.
//
// Ported from the old tree's lib/loads_screen.dart, whose fields, keys and
// workbook cells are kept exactly: the project stores them under the same keys
// loadsInputsFromProject reads, so what is typed here is what the design uses.
//
// A field starts empty when the project holds nothing. An empty field is not a
// zero: computeLoads refuses while any of the eight is absent, and the screen
// names the ones it is waiting for instead of printing a design load built on a
// number nobody typed.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../engine/design/loads/loads_engine.dart';
import '../../engine/input/loads/wall_load.dart';
import '../../engine/input/materials/material_tables.dart';
import '../../engine/input/project/project.dart';
import '../../l10n/l10n.dart';
import '../../state/project_store.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/section_card.dart';

/// One load input: the key the project stores, the words the screen prints, the
/// unit, and the cell it lives in on his sheet.
class LoadsField {
  const LoadsField(this.key, this.labelEn, this.unit, this.cell, this.sheet);
  final String key;
  final String labelEn;
  final String unit;
  final String cell;
  final String sheet;
}

const List<LoadsField> kLoadsFields = <LoadsField>[
  LoadsField('gConc', 'Concrete unit weight', 'kN/m³', 'C30', 'Inputs'),
  LoadsField('finishes', 'Floor finishes', 'kN/m²', 'C23', 'Loads'),
  LoadsField('plaster', 'Soffit plaster', 'kN/m²', 'C24', 'Loads'),
  LoadsField('partitions', 'Partitions', 'kN/m²', 'C76', 'Inputs'),
  LoadsField('extra', 'Extra dead', 'kN/m²', 'C77', 'Inputs'),
  LoadsField('roofFinishes', 'Roof finishes', 'kN/m²', 'C78', 'Inputs'),
  LoadsField('live', 'Live load, floor', 'kN/m²', 'C135', 'Inputs'),
  LoadsField('roofLive', 'Live load, roof', 'kN/m²', 'C79', 'Inputs'),
];

/// The wall's own three inputs: the brick he is building with, the wall's
/// thickness, and the plaster's. The weight is computed from them and shown
/// with the parts it is made of, because a single number for every wall is a
/// wall nobody described.
const List<LoadsField> kWallFields = <LoadsField>[
  LoadsField('thicknessMm', 'Wall thickness', 'mm', '', ''),
  LoadsField('plasterMm', 'Plaster thickness', 'mm', '', ''),
];

class LoadsScreen extends StatefulWidget {
  const LoadsScreen({super.key, this.project, this.save, this.slabThicknessMm});

  final Project? project;
  final Future<SaveResult> Function(Project)? save;

  /// The slab's thickness, which the model owns. Null when the model has none,
  /// and then the chain is not computed: two homes for one thickness is two
  /// answers to the same question.
  final double? slabThicknessMm;

  @override
  State<LoadsScreen> createState() => _LoadsScreenState();
}

class _LoadsScreenState extends State<LoadsScreen> {
  late final List<TextEditingController> _c = <TextEditingController>[
    for (final LoadsField f in kLoadsFields)
      TextEditingController(text: _text(_read(f.key))),
  ];

  late final List<TextEditingController> _w = <TextEditingController>[
    for (final LoadsField f in kWallFields)
      TextEditingController(text: _text(_readWall(f.key))),
  ];

  late String? _brickId = widget.project?.value<String>('wall', 'brick');

  double? _read(String key) => widget.project?.maybeNumber('loads', key);
  double? _readWall(String key) => widget.project?.maybeNumber('wall', key);

  static String _text(double? v) =>
      v == null ? '' : (v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v');

  @override
  void dispose() {
    for (final TextEditingController c in _c) {
      c.dispose();
    }
    for (final TextEditingController c in _w) {
      c.dispose();
    }
    super.dispose();
  }

  BrickType? get _brick => _brickId == null ? null : BrickType.byId(_brickId!);

  double? _wallValue(int i) =>
      double.tryParse(_w[i].text.trim().replaceAll(',', '.'));

  /// The wall's weight, or null while one of its three inputs is absent.
  double? get _wallLoad {
    final BrickType? b = _brick;
    final double? t = _wallValue(0);
    final double? pl = _wallValue(1);
    if (b == null || t == null || pl == null) return null;
    return wallLoadKnm2(brick: b, thicknessMm: t, plasterMm: pl);
  }

  void _writeWall(int i, String raw) {
    final Project? p = widget.project;
    setState(() {});
    if (p == null) return;
    p.modules['wall'] ??= <String, dynamic>{};
    final double? v = double.tryParse(raw.trim().replaceAll(',', '.'));
    if (v == null) {
      p.modules['wall']!.remove(kWallFields[i].key);
    } else {
      p.modules['wall']![kWallFields[i].key] = v;
    }
    final writer = widget.save ?? ProjectStore().save;
    writer(p);
  }

  void _writeBrick(String? id) {
    setState(() => _brickId = id);
    final Project? p = widget.project;
    if (p == null) return;
    p.modules['wall'] ??= <String, dynamic>{};
    if (id == null) {
      p.modules['wall']!.remove('brick');
    } else {
      p.modules['wall']!['brick'] = id;
    }
    final writer = widget.save ?? ProjectStore().save;
    writer(p);
  }

  double? _value(int i) =>
      double.tryParse(_c[i].text.trim().replaceAll(',', '.'));

  List<LoadsField> get _missing {
    final out = <LoadsField>[];
    for (var i = 0; i < kLoadsFields.length; i++) {
      if (_value(i) == null) out.add(kLoadsFields[i]);
    }
    return out;
  }

  LoadsInputs? get _inputs {
    final double? t = widget.slabThicknessMm;
    if (_missing.isNotEmpty || t == null) return null;
    return LoadsInputs(
      gConc: _value(0)!,
      tSlab: t,
      finishes: _value(1),
      plaster: _value(2),
      partitions: _value(3),
      extra: _value(4),
      roofFinishes: _value(5),
      live: _value(6),
      roofLive: _value(7),
    );
  }

  void _write(int i, String raw) {
    final Project? p = widget.project;
    setState(() {});
    if (p == null) return;
    p.modules['loads'] ??= <String, dynamic>{};
    final double? v = double.tryParse(raw.trim().replaceAll(',', '.'));
    if (v == null) {
      p.modules['loads']!.remove(kLoadsFields[i].key);
    } else {
      p.modules['loads']![kLoadsFields[i].key] = v;
    }
    final writer = widget.save ?? ProjectStore().save;
    writer(p);
  }

  @override
  Widget build(BuildContext context) {
    // The tokens are the app's theme extension, not a global: a screen built in
    // a test with its own theme still has them, and this file does not need the
    // app's state to draw.
    final AppTokens t =
        Theme.of(context).extension<AppTokens>() ?? AppTokens.light;
    final LoadsInputs? inputs = _inputs;
    final LoadsResult? loads = inputs == null ? null : computeLoads(inputs);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        SectionCard(
          title: tr('Loads'),
          subtitle: widget.project == null
              ? tr('No project open')
              : tr('The sheet holds these eight'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (var i = 0; i < kLoadsFields.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(tr(kLoadsFields[i].labelEn),
                                style: ts(context, size: 13)),
                            Text(
                              '${kLoadsFields[i].sheet} ${kLoadsFields[i].cell}',
                              style: ts(context, size: 10.5, color: t.faint),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: 110,
                        child: TextField(
                          key: ValueKey<String>(kLoadsFields[i].key),
                          controller: _c[i],
                          textAlign: TextAlign.center,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          inputFormatters: <TextInputFormatter>[
                            FilteringTextInputFormatter.allow(
                                RegExp(r'[0-9.,]')),
                          ],
                          decoration: InputDecoration(
                            isDense: true,
                            suffixText: kLoadsFields[i].unit,
                          ),
                          onChanged: (String v) => _write(i, v),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        SectionCard(
          title: tr('Wall weight'),
          subtitle: tr('from the brick density, the thickness and the plaster on both faces'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: <Widget>[
                    Expanded(child: Text(tr('Brick'), style: ts(context, size: 13))),
                    SizedBox(
                      width: 190,
                      child: DropdownButton<String>(
                        key: const ValueKey<String>('brick'),
                        isExpanded: true,
                        value: _brickId,
                        hint: Text(tr('not said'), style: ts(context, size: 12)),
                        items: <DropdownMenuItem<String>>[
                          for (final BrickType b in BrickType.all)
                            DropdownMenuItem<String>(
                              value: b.id,
                              child: Text(tr(b.label), style: ts(context, size: 12)),
                            ),
                        ],
                        onChanged: _writeBrick,
                      ),
                    ),
                  ],
                ),
              ),
              for (var i = 0; i < kWallFields.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(tr(kWallFields[i].labelEn),
                            style: ts(context, size: 13)),
                      ),
                      SizedBox(
                        width: 110,
                        child: TextField(
                          key: ValueKey<String>(kWallFields[i].key),
                          controller: _w[i],
                          textAlign: TextAlign.center,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          inputFormatters: <TextInputFormatter>[
                            FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                          ],
                          decoration: InputDecoration(
                            isDense: true,
                            suffixText: kWallFields[i].unit,
                          ),
                          onChanged: (String v) => _writeWall(i, v),
                        ),
                      ),
                    ],
                  ),
                ),
              // The weight and the parts it is made of: a wall weighed as one
              // number hides which of the three inputs moved it.
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(tr('Wall weight'), style: ts(context, size: 13)),
                    ),
                    Text(
                      _wallLoad == null
                          ? tr('Not computed')
                          : '${_wallLoad!.toStringAsFixed(2)} kN/m²',
                      style: ts(context, size: 14, weight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        SectionCard(
          title: tr('Results'),
          subtitle:
              loads == null ? tr('Not computed') : tr('Each row with its own cell'),
          child: loads == null
              ? Text(
                  '${tr('Not computed')} — ${tr('missing')}: '
                  '${<String>[
                    ..._missing.map((LoadsField f) => tr(f.labelEn)),
                    if (widget.slabThicknessMm == null) tr('Slab thickness'),
                  ].join(' · ')}',
                  style: ts(context, size: 12.5, color: t.amber),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (final (String, double, String) row in <
                        (String, double, String)>[
                      ('Self weight', loads.selfWeight, 'kN/m²'),
                      ('Dead, floor', loads.deadFloor, 'kN/m²'),
                      ('Live, floor', loads.liveFloor, 'kN/m²'),
                      ('Ultimate, floor', loads.ultimateFloor, 'kN/m²'),
                      ('Ultimate, roof', loads.ultimateRoof, 'kN/m²'),
                    ])
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child:
                                  Text(tr(row.$1), style: ts(context, size: 13)),
                            ),
                            Text(
                              '${row.$2.toStringAsFixed(2)} ${row.$3}',
                              style: ts(context,
                                  size: 14, weight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}
