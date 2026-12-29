// The areal load chain: what a square metre of floor carries, and the one number
// the rest of the app designs on.
//
// The engine does the arithmetic and names the cell each step lands in
// (Loads!C23 to C35). This page is the inputs and the chain, in the sheet's own
// order, and it prints "not computed" until every input is the engineer's: a
// load that was never entered is not a zero, and a zero would be inherited by
// every footing under it.
import 'package:flutter/material.dart';

import '../../design/sheet_field.dart';
import '../../design/sheet_value.dart';
import '../../engine/design/loads/loads_engine.dart';
import '../../engine/input/loads/loads_inputs.dart';
import '../../engine/input/project/project.dart';
import '../../l10n/l10n.dart';
import '../../state/app_state.dart';
import '../../state/project_store.dart';
import '../../theme/field_text.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/section_card.dart';

/// The seven facts about the building the chain reads, in the sheet's order.
const List<(String, String)> kLoadFields = <(String, String)>[
  ('finishes', 'Floor finishes'),
  ('plaster', 'Soffit plaster'),
  ('partitions', 'Partitions'),
  ('extra', 'Other dead load'),
  ('roofFinishes', 'Roof finishes'),
  ('live', 'Live load, floors'),
  ('roofLive', 'Live load, roof'),
];

class LoadsScreen extends StatefulWidget {
  const LoadsScreen({super.key, this.project, this.save});

  final Project? project;
  final Future<SaveResult> Function(Project)? save;

  @override
  State<LoadsScreen> createState() => _LoadsScreenState();
}

class _LoadsScreenState extends State<LoadsScreen> {
  static const String _module = 'loads';

  late final Map<String, TextEditingController> _c = <String, TextEditingController>{
    // The concrete's own weight. A fact about the material, not a choice: it is
    // shown, it is editable, and it is the only field here with a start value.
    'gConc': TextEditingController(text: '25'),
    for (final (String key, String _) in kLoadFields)
      key: TextEditingController(text: ''),
  };

  bool _loaded = false;

  @override
  void dispose() {
    for (final TextEditingController c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    final Project? p = widget.project ?? context.app.project;
    if (p == null) return;
    for (final String key in _c.keys) {
      final double? v = p.maybeNumber(_module, key);
      if (v != null) _c[key]!.text = fieldText(v);
    }
    // A number on the screen that the project does not hold is a number nobody
    // saved. The concrete's weight starts at 25 in the field, and it was never
    // written: the load model stayed incomplete, and every page below this one
    // refused with "the loads are not entered" while this page showed a load.
    if (p.maybeNumber(_module, 'gConc') == null) {
      final double? start = double.tryParse(_c['gConc']!.text.trim());
      if (start != null) {
        p.setValue(_module, 'gConc', start);
        // No revision bump here: this runs while the page is first built, and
        // notifying a listener during a build is the setState-during-build
        // assertion. Nothing below has read the number yet.
        (widget.save ?? context.app.saveProject)(p);
      }
    }
  }


  double? _num(String key) {
    final String raw = _c[key]!.text.trim();
    if (raw.isEmpty) return null;
    return double.tryParse(raw.replaceAll(',', '.'));
  }

  /// The slab's thickness is the model's, not this page's: two homes for one
  /// thickness are two answers to the same question.
  double? get _slabThicknessMm {
    final double? m = context.app.model?.slabThicknessM;
    if (m == null || m <= 0) return null;
    return m * 1000;
  }

  /// The inputs the chain is given, or null while a number it needs is not the
  /// engineer's yet.
  LoadsInputs? get _inputs {
    final double? g = _num('gConc');
    final double? t = _slabThicknessMm;
    if (g == null || t == null) return null;
    return LoadsInputs(
      gConc: g,
      tSlab: t,
      finishes: _num('finishes'),
      plaster: _num('plaster'),
      partitions: _num('partitions'),
      extra: _num('extra'),
      roofFinishes: _num('roofFinishes'),
      live: _num('live'),
      roofLive: _num('roofLive'),
    );
  }

  void _persist(String key, String raw) {
    final Project? p = widget.project ?? context.app.project;
    if (p == null) return;
    final double? v = double.tryParse(raw.trim().replaceAll(',', '.'));
    if (v == null) {
      p.clear(_module, key);
    } else {
      p.setValue(_module, key, v);
    }
    // A load typed here is a footing sized again: the pages that cache a design
    // are told, so the number on them is this project's and not the last read.
    context.app.noteValueWritten();
    // The app's one store, so a failure lands in AppState.lastSave and the
    // shell's banner says so.
    (widget.save ?? context.app.saveProject)(p);
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final LoadsInputs? inputs = _inputs;
    final LoadsResult? r = inputs == null ? null : computeLoads(inputs);
    final ServiceRatio? ratio = r == null ? null : serviceRatioOf(r);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        SectionCard(
          title: tr('LOADS'),
          subtitle: tr('what a square metre of floor carries'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _field('Concrete unit weight', 'gConc', unit: 'kN/m3'),
              _readOnly(
                context,
                t,
                '${tr('Slab thickness')} · ${tr('from the model')}',
                _slabThicknessMm == null
                    ? SheetValue.missingValue
                    : '${fieldText(_slabThicknessMm!)} mm',
              ),
              const SizedBox(height: 8),
              for (final (String key, String label) in kLoadFields)
                _field(label, key, unit: 'kN/m2'),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: tr('THE CHAIN'),
          subtitle: r == null
              ? tr('not computed')
              : tr('every step, in the cell the sheet stores it in'),
          child: r == null ? _waiting(context, t) : _chain(context, r, ratio),
        ),
        const SizedBox(height: 12),
        Text(
          tr('The factors are the code\'s, not the project\'s: 1.4 on the dead load '
              'and 1.6 on the live one, and they are not editable here.'),
          style: ts(context, size: 11.5, color: t.faint),
        ),
      ],
    );
  }

  /// The inputs the chain is still missing, by the name the page gives them.
  Widget _waiting(BuildContext context, AppTokens t) {
    final List<String> waiting = <String>[
      if (_num('gConc') == null) tr('Concrete unit weight'),
      if (_slabThicknessMm == null) tr('Slab thickness'),
      for (final (String key, String label) in kLoadFields)
        if (_num(key) == null) tr(label),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(tr('nothing is computed until these are entered'),
            style: ts(context, size: 12, color: t.muted)),
        const SizedBox(height: 6),
        for (final String w in waiting)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Text('· $w', style: ts(context, size: 12, color: t.amber)),
          ),
      ],
    );
  }

  Widget _chain(BuildContext context, LoadsResult r, ServiceRatio? ratio) {
    final List<(String, double, String)> rows = <(String, double, String)>[
      ('Self weight of the slab', r.selfWeight, 'C27'),
      ('Superimposed dead', r.superDead, 'C25'),
      ('Dead load, floor', r.deadFloor, 'C28'),
      ('Dead load, roof', r.deadRoof, 'C29'),
      ('Live load, floor', r.liveFloor, 'C30'),
      ('Live load, roof', r.liveRoof, 'C31'),
      ('Ultimate, floor', r.ultimateFloor, 'C32'),
      ('Ultimate, roof', r.ultimateRoof, 'C33'),
      ('Ultimate, governing', r.ultimate, 'C34'),
      ('Service', r.service, 'C35'),
    ];
    return Column(
      children: <Widget>[
        for (final (String label, double v, String cell) in rows)
          SheetValue(
            label: tr(label),
            value: v.toStringAsFixed(2),
            unit: 'kN/m2',
            source: 'Loads!$cell',
          ),
        if (ratio != null)
          SheetValue(
            label: tr('Service to ultimate ratio'),
            value: ratio.ratio.toStringAsFixed(4),
            source: ratio.capped
                ? trf('capped at {0}: the raw ratio was {1}',
                    <String>[ServiceRatio.cap.toStringAsFixed(1), ratio.raw.toStringAsFixed(4)])
                : tr('computed from this project\'s two totals'),
          ),
      ],
    );
  }

  Widget _field(String label, String key, {String unit = ''}) => SheetField(
    label: tr(label),
    unit: unit,
    hint: tr('not stated'),
    controller: _c[key]!,
    onChanged: (String raw) {
      _persist(key, raw);
      setState(() {});
    },
  );

  Widget _readOnly(BuildContext context, AppTokens t, String label, String value) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: <Widget>[
            Expanded(child: Text(label, style: ts(context, size: 12.5))),
            Text(value, style: ts(context, size: 12.5, color: t.muted)),
          ],
        ),
      );
}
