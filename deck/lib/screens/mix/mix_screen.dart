// The concrete mix: one cubic metre, out of the project's own materials.
//
// The engine (lib/engine/design/quantities/mix_design.dart) does the
// absolute-volume calculation: the mean strength from fcu and k times the
// standard deviation, the water/cement ratio from the strength table and capped
// by the durability ceiling, the cement from water over that ratio with the
// minimum applied, and the aggregate split by the sand percentage.
//
// This page is the fifteen numbers that block holds and the mix they make. The
// block is the project's own, stored under `materials` / `mix`, and it is the
// only place the mix is written: nothing in this build wrote it, so the page
// that reads it is the page that takes it.
//
// Nothing here defaults. MixInputs.read names every key the project does not
// hold, and a mix built from a half block is a mix of numbers nobody entered.
import 'package:flutter/material.dart';

import '../../design/sheet_field.dart';
import '../../design/sheet_value.dart';
import '../../engine/design/quantities/mix_design.dart';
import '../../engine/input/materials/mix_inputs.dart';
import '../../engine/input/project/project.dart';
import '../../l10n/l10n.dart';
import '../../state/app_state.dart';
import '../../state/project_store.dart';
import '../../theme/field_text.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/section_card.dart';
import '../../engine/input/tools/number_input.dart';

/// The unit each number of the block is entered in. The block itself carries no
/// units - it is fifteen numbers - so the unit is stated here, once, beside the
/// field that takes it.
const Map<String, String> kMixUnits = <String, String>{
  'fcuMpa': 'MPa',
  'maxAggregateMm': 'mm',
  'stdDeviationMpa': 'MPa',
  'sandPercent': '%',
  'minCementKgM3': 'kg/m3',
  'sandBulkKgM3': 'kg/m3',
  'gravelBulkKgM3': 'kg/m3',
  'airPercent': '%',
  'admixturePercent': '%',
};

/// The block's numeric keys, in the order the block lists them.
List<String> get kMixNumberKeys => <String>[
  for (final String key in MixInputs.keys)
    if (key != 'slump') key,
];

class MixScreen extends StatefulWidget {
  const MixScreen({super.key, this.project});

  final Project? project;

  @override
  State<MixScreen> createState() => _MixScreenState();
}

class _MixScreenState extends State<MixScreen> {
  static const String _module = 'materials';
  static const String _key = 'mix';

  late final Map<String, TextEditingController> _c = <String, TextEditingController>{
    for (final String key in kMixNumberKeys) key: TextEditingController(text: ''),
  };

  SlumpClass? _slump;
  /// The project this page last read its fields from. The identity, not a
  /// flag: a page opened before the project exists has to load when it arrives,
  /// and a page whose project is replaced has to load the new one.
  Project? _loadedFor;

  @override
  void dispose() {
    for (final TextEditingController c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Project? get _project => widget.project ?? context.app.project;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final Project? p0 = context.app.project;
    if (p0 == null || identical(_loadedFor, p0)) return;
    _loadedFor = p0;
    final Object? stored = _project?.value<Object?>(_module, _key);
    if (stored is! Map) return;
    for (final String key in kMixNumberKeys) {
      final Object? v = stored[key];
      if (v is num) _c[key]?.text = fieldText(v.toDouble());
    }
    final Object? slump = stored['slump'];
    if (slump is String) _slump = SlumpClass.fromLabel(slump);
  }


  /// The block as the project holds it now: whatever is typed, and the slump.
  /// A field nobody has filled is absent from the block rather than stored as a
  /// zero, because [MixInputs.read] names an absent key and a zero is a number
  /// the engineer never entered.
  Map<String, dynamic> get _block {
    final Map<String, dynamic> out = <String, dynamic>{};
    for (final String key in kMixNumberKeys) {
      final String raw = _c[key]?.text.trim() ?? '';
      if (raw.isEmpty) continue;
      final double? v = parseFieldNumber(raw.replaceAll(',', '.'));
      if (v != null) out[key] = v;
    }
    final SlumpClass? s = _slump;
    if (s != null) out['slump'] = s.label;
    return out;
  }

  void _persist() {
    final Project? p = _project;
    if (p == null) return;
    p.setValue(_module, _key, _block);
    context.app.noteValueWritten();
    context.app.saveProject(p);
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final MixInputsRead read = MixInputs.read(_block);

    // The engine refuses a block whose numbers its tables cannot carry, and it
    // says which number and why. The refusal is printed rather than swallowed:
    // a page that shows nothing beside a block it could not compute reads as a
    // page that has nothing to say.
    MixDesign? design;
    String? refusal;
    final MixInputs? inputs = read.inputs;
    if (inputs != null) {
      try {
        design = MixDesign.compute(inputs);
      } on ArgumentError catch (e) {
        refusal = '${e.message}';
      }
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        SectionCard(
          title: tr('CONCRETE MIX'),
          subtitle: tr('the block a cubic metre is made from'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _slumpRow(context, t),
              for (final String key in kMixNumberKeys)
                _field(context, key, _c[key]),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: tr('THE MIX'),
          subtitle: design == null
              ? tr('not computed')
              : tr('the mix these numbers make, per cubic metre'),
          child: design == null
              ? _waiting(context, t, read, refusal)
              : _design(context, t, design),
        ),
      ],
    );
  }

  Widget _slumpRow(BuildContext context, AppTokens t) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(tr('the slump class'), style: ts(context, size: 12.5)),
          ),
          DropdownButton<SlumpClass>(
            value: _slump,
            hint: Text(tr('not stated'), style: ts(context, size: 12, color: t.muted)),
            items: <DropdownMenuItem<SlumpClass>>[
              for (final SlumpClass s in SlumpClass.values)
                DropdownMenuItem<SlumpClass>(
                  value: s,
                  child: Text(s.label, style: ts(context, size: 12.5)),
                ),
            ],
            onChanged: (SlumpClass? s) {
              setState(() => _slump = s);
              _persist();
            },
          ),
        ],
      ),
    );
  }

  Widget _field(BuildContext context, String key, TextEditingController? controller) {
    // A key with no box is a key the block lists and this page does not draw.
    // It is still printed, with its name: a row that disappears leaves the
    // reader unable to tell a mix this build does not enter from a mix he
    // forgot to fill - and the second one is the one he would go looking for.
    if (controller == null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          trf('{0} · this build does not enter it', <String>[
            tr(MixInputs.keyLabels[key] ?? key),
          ]),
          style: const TextStyle(fontSize: 12, height: 1.35),
        ),
      );
    }
    return SheetField(
      label: tr(MixInputs.keyLabels[key] ?? key),
      unit: kMixUnits[key] ?? '',
      hint: tr('not stated'),
      controller: controller,
      onChanged: (String raw) {
        _persist();
        setState(() {});
      },
    );
  }

  /// What the mix is waiting for: every key the block does not hold, by the
  /// name the field above it carries, and no number at all.
  Widget _waiting(BuildContext context, AppTokens t, MixInputsRead read, String? refusal) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(tr('the mix is not computed until these are entered'),
            style: ts(context, size: 12, color: t.muted)),
        const SizedBox(height: 6),
        for (final String missing in read.missing)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Text('· ${tr(missing)}',
                style: ts(context, size: 12, color: t.amber)),
          ),
        if (refusal != null) ...<Widget>[
          const SizedBox(height: 8),
          Text(tr('the engine refused these inputs'), style: ts(context, size: 12, color: t.amber)),
          const SizedBox(height: 2),
          Text(tr(refusal), style: ts(context, size: 11.5, color: t.muted)),
        ],
      ],
    );
  }

  Widget _design(BuildContext context, AppTokens t, MixDesign m) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SheetValue(
          label: tr('the mean strength'),
          value: m.meanStrengthMpa.toStringAsFixed(2),
          unit: 'MPa',
        ),
        SheetValue(
          label: tr('w/c from the strength'),
          value: m.waterCementRatioFromStrength.toStringAsFixed(4),
        ),
        SheetValue(
          label: tr('w/c used'),
          value: m.waterCementRatio.toStringAsFixed(4),
          state: m.waterCementRatio < m.waterCementRatioFromStrength
              ? tr('held to the durability ceiling')
              : null,
          stateColor: t.amber,
        ),
        SheetValue(
          label: tr('water'),
          value: m.waterKgM3.toStringAsFixed(1),
          unit: 'kg/m3',
        ),
        SheetValue(
          label: tr('cement'),
          value: m.cementKgM3.toStringAsFixed(1),
          unit: 'kg/m3',
        ),
        SheetValue(
          label: tr('admixture'),
          value: m.admixtureKgM3.toStringAsFixed(2),
          unit: 'kg/m3',
        ),
        SheetValue(
          label: tr('aggregate by volume'),
          value: m.aggregateVolumeFraction.toStringAsFixed(4),
          unit: 'm3',
        ),
        SheetValue(
          label: tr('sand'),
          value: m.sandKgM3.toStringAsFixed(1),
          unit: 'kg/m3',
        ),
        SheetValue(
          label: tr('gravel'),
          value: m.gravelKgM3.toStringAsFixed(1),
          unit: 'kg/m3',
        ),
        SheetValue(
          label: tr('the density'),
          value: m.densityKgM3.toStringAsFixed(1),
          unit: 'kg/m3',
        ),
        SheetValue(
          label: tr('bags per cubic metre'),
          value: m.bagsPerM3.toStringAsFixed(3),
        ),
        SheetValue(
          label: tr('sand, loose volume'),
          value: m.sandM3PerM3.toStringAsFixed(4),
          unit: 'm3',
        ),
        SheetValue(
          label: tr('gravel, loose volume'),
          value: m.gravelM3PerM3.toStringAsFixed(4),
          unit: 'm3',
        ),
        const SizedBox(height: 8),
        if (m.notes.isEmpty)
          Text(tr('nothing to note'), style: ts(context, size: 12, color: t.muted))
        else
          for (final String note in m.notes)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text('· ${tr(note)}',
                  style: ts(context, size: 12, color: t.amber)),
            ),
      ],
    );
  }
}
