// مدخلات الحصر — the wall, its openings, its finish and the two mortars the
// bill is priced from.
//
// `MaterialInputs.read` names every key it does not find, and this card is the
// only writer of all of them: the module had a `saveTo` that nothing called and
// no screen at all, so a project's bill was computed from a set of keys nobody
// had entered and the takeoff refused with a list of inputs the app had no
// field for. The mix block is the one key here that another card owns - the mix
// screen writes `materials/mix` - so it is not on this card and not in its
// field lists.
import 'package:flutter/material.dart';

import '../../engine/input/materials/material_inputs.dart';
import '../../engine/input/materials/material_tables.dart';
import '../../engine/input/project/project.dart';
import '../../l10n/l10n.dart';
import '../../state/app_state.dart';
import '../../state/project_store.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/pressable.dart';
import '../../widgets/section_card.dart';
import 'soil_section.dart';

class MaterialsSection extends StatelessWidget {
  const MaterialsSection({
    super.key,
    required this.project,
    this.save,
    this.onChanged,
  });

  final Project? project;
  final Future<SaveResult> Function(Project)? save;
  final VoidCallback? onChanged;

  /// The numbers, with the cell each one comes from in the sheet.
  ///
  /// The waste allowance is on the card although it is a table constant: stored
  /// when he changes it, `جداول Tables!C88`'s 5 % when he does not. A field is
  /// where a number that can differ per project is stated.
  static const List<(String, String, String, String)> numberFields =
      <(String, String, String, String)>[
    (MaterialInputs.openingsKey, 'Openings percentage', '%', 'Inputs!C83'),
    (MaterialInputs.externalThicknessKey, 'External wall thickness', 'mm',
        'Inputs!C80'),
    (MaterialInputs.internalThicknessKey, 'Internal wall thickness', 'mm',
        'Inputs!C86'),
    (MaterialInputs.wallHeightKey, 'Wall height, for the quantities', 'm',
        'Inputs!C82'),
    (MaterialInputs.internalLengthKey, 'Internal wall per m2 of floor', 'm/m2',
        'Inputs!C87'),
    (MaterialInputs.plasterKey, 'Plaster thickness', 'mm', 'Inputs!C84'),
    (MaterialInputs.floorMortarKey, 'Floor mortar thickness', 'mm', 'Inputs!C71'),
    (MaterialInputs.sandFillKey, 'Sand fill thickness', 'mm', 'Inputs!C73'),
    (MaterialInputs.brickWasteKey, 'Brick waste', '%', 'Tables!C88'),
  ];

  /// The four choices, by the key each one writes.
  static const List<(String, String)> choiceFields = <(String, String)>[
    (MaterialInputs.externalBrickKey, 'External wall brick'),
    (MaterialInputs.internalBrickKey, 'Internal wall brick'),
    (MaterialInputs.masonryMortarKey, 'Masonry mortar'),
    (MaterialInputs.plasterMortarKey, 'Plaster mortar'),
  ];

  double? _value(String key) =>
      project?.value<num>(MaterialInputs.module, key)?.toDouble();

  String? _choice(String key) =>
      project?.value<String>(MaterialInputs.module, key);

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final MaterialInputsRead read = MaterialInputs.read(project);
    return SectionCard(
      title: tr('Materials'),
      subtitle: project == null
          ? tr('No project open')
          : read.complete
              ? tr('The bill reads these, and nothing else')
              : '${tr('Not entered')}: ${read.missing.map(tr).join(' · ')}'
                  '\n${tr('the design does not run until they are entered')}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final (String key, String label, String unit, String cell)
              in numberFields)
            _numberRow(
              context,
              t,
              key: key,
              labelEn: label,
              unit: unit,
              cell: cell,
            ),
          for (final (String key, String label) in choiceFields) ...<Widget>[
            const SizedBox(height: 8),
            _choiceRow(context, t, key: key, labelEn: label),
          ],
        ],
      ),
    );
  }

  Widget _numberRow(
    BuildContext context,
    AppTokens t, {
    required String key,
    required String labelEn,
    required String unit,
    required String cell,
  }) {
    final double? v = _value(key);
    return Pressable(
      onTap: project == null
          ? null
          : () => _edit(context,
              key: key, labelEn: labelEn, unit: unit, cell: cell),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(tr(labelEn), style: ts(context, size: 13)),
                  const SizedBox(height: 2),
                  Text(cell, style: ts(context, size: 10.5, color: t.faint)),
                ],
              ),
            ),
            Text(
              v == null
                  ? tr('not entered')
                  : '${v.toStringAsFixed(v == v.roundToDouble() ? 0 : 2)}'
                      '${unit.isEmpty ? '' : ' $unit'}',
              style: ts(context, size: 13.5, color: v == null ? t.muted : null),
            ),
          ],
        ),
      ),
    );
  }

  Widget _choiceRow(
    BuildContext context,
    AppTokens t, {
    required String key,
    required String labelEn,
  }) {
    final String? current = _choice(key);
    final bool mortar = key == MaterialInputs.masonryMortarKey ||
        key == MaterialInputs.plasterMortarKey;
    final List<(String, String)> options = mortar
        ? <(String, String)>[
            for (final MortarMix m in MortarMix.all) (m.id, m.label),
          ]
        : <(String, String)>[
            for (final BrickType b in BrickType.all) (b.id, b.label),
          ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(tr(labelEn), style: ts(context, size: 13)),
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: <Widget>[
            for (final (String id, String label) in options)
              ChoiceChip(
                label: Text(tr(label)),
                selected: current == id,
                onSelected: project == null
                    ? null
                    : (_) => _write(context, key, id),
              ),
          ],
        ),
      ],
    );
  }

  Future<void> _edit(
    BuildContext context, {
    required String key,
    required String labelEn,
    required String unit,
    required String cell,
  }) async {
    final Project? p = project;
    if (p == null) return;
    final double? next = await Navigator.of(context).push<double>(
      MaterialPageRoute<double>(
        fullscreenDialog: true,
        builder: (BuildContext c) => ValueEditorScreen(
          title: tr(labelEn),
          unit: unit,
          cell: cell,
          initial: _value(key),
        ),
      ),
    );
    if (next == null) return;
    await _write(context, key, next);
  }

  /// One key, written through the project's own store. A value of null clears
  /// it, so an emptied field is absent again and the takeoff names it.
  Future<void> _write(BuildContext context, String key, Object? value) async {
    final Project? p = project;
    if (p == null) return;
    if (value == null) {
      p.clear(MaterialInputs.module, key);
    } else {
      p.setValue(MaterialInputs.module, key, value);
    }
    context.app.noteValueWritten();
    // The app's own store, not a new one: a store made here has its own write
    // chain, and two chains writing one file is the temp-file race the store's
    // own comment names - a save that fails with the file already on disk.
    final Future<SaveResult> Function(Project) writer =
        save ?? context.app.store.save;
    final SaveResult r = await writer(p);
    if (r.ok) onChanged?.call();
  }
}
