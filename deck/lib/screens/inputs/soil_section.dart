// التربة — three values the design cannot start without, and the cell each one
// comes from in the workbook.
//
// One rule decides the shape of this file: a read card does not carry an edit
// field. The card prints what the project holds and where it came from; the
// number is changed on its own screen, one field at a time, and the card shows
// the result when it comes back. A field inside a read card makes two places
// that can change one value, and the second one is always the one nobody
// remembers.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../engine/input/project/project.dart';
import '../../engine/input/project/soil_inputs.dart';
import '../../l10n/l10n.dart';
import '../../state/project_store.dart';
import '../../state/app_state.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../engine/input/project/storage_keys.dart';
import '../../widgets/pressable.dart';
import '../../widgets/section_card.dart';

/// One soil value, with the workbook cell that defines it.
class SoilField {
  const SoilField({
    required this.storage,
    required this.labelEn,
    required this.unit,
    required this.cell,
    this.decimals = 2,
    this.required = false,
  });

  /// The key inside the project's 'soil' module, from the registry.
  final StorageKey storage;

  /// The name the key is stored under, read off the registry.
  String get key => storage.storedAs;

  /// The dictionary key; the Arabic lives in the dictionary, not here.
  final String labelEn;
  final String unit;

  /// Where the sheet keeps it, printed beside the field so a reader can go back
  /// to the workbook and check it in a second.
  final String cell;
  final int decimals;

  /// A value the design cannot start without. A missing one is not a blank
  /// that reads as an answer: the row says it was never entered and the card
  /// says what stops.
  final bool required;
}

const List<SoilField> kSoilFields = <SoilField>[
  SoilField(storage: StorageKey.soilBearing, labelEn: 'Allowable bearing', unit: 'kN/m²', cell: 'Inputs!C90', required: true),
  SoilField(storage: StorageKey.soilFoundingDepth, labelEn: 'Founding depth', unit: 'm', cell: 'Inputs!C91', required: true),
  // The sheet's own words: 'وزن التربة فوق القاعدة | Soil unit weight'. Not
  // "above the footing" - that was my gloss, and a label the engineer cannot
  // find in his own sheet is a label he has to translate back.
  SoilField(storage: StorageKey.soilUnitWeight, labelEn: 'Soil unit weight', unit: 'kN/m³', cell: 'Inputs!C92', required: true),
];

class SoilSection extends StatelessWidget {
  const SoilSection({super.key, required this.project, this.save, this.onChanged});

  /// The open project, or null when none is open. A null project still shows
  /// the fields, with an em dash for every value: the screen says what it does
  /// not know instead of showing a zero nobody typed.
  final Project? project;

  /// How the changed project is written back. Given in a test.
  final Future<SaveResult> Function(Project)? save;

  /// Called after a value is written, so the screen above can rebuild.
  final VoidCallback? onChanged;

  /// The value the card shows and the editor opens on.
  ///
  /// The bearing capacity is the one value whose home moved: a project saved
  /// before the move holds it under the footings module, and the footings card
  /// already reads it from there and says so. This card has to read the same
  /// number and say the same sentence - two cards on one project showing a
  /// number and a dash for the same value is the bug this whole change is
  /// about, one layer up. The old key is read here; nothing writes it.
  double? _value(StorageKey key) {
    final Project? p = project;
    if (p == null) return null;
    if (key == StorageKey.soilBearing) return typedBearingOf(p).value;
    return soilNumberOf(p, key).value;
  }

  /// The sentence this row prints when an older key answered for the number it
  /// shows, or null when the card's own key did.
  ///
  /// The founding level and the unit weight moved to this card on 28 December,
  /// and the bearing capacity moved before them: a project saved by an older
  /// build still holds one or more of them under `footings/`, and this card has
  /// to read the same number the footings card reads and say the same sentence.
  /// Two cards on one project showing a number and a dash for one value is the
  /// bug this whole change is about.
  String? _noteFor(StorageKey key) {
    final Project? p = project;
    if (p == null) return null;
    if (key == StorageKey.soilBearing) {
      return typedBearingOf(p).source == BearingSource.legacy
          ? 'from the footings field of an older project'
          : null;
    }
    return oldFieldNote(soilNumberOf(p, key));
  }

  Future<void> _edit(BuildContext context, SoilField f) async {
    final Project? p = project;
    if (p == null) return;
    final double? next = await Navigator.of(context).push<double>(
      MaterialPageRoute<double>(
        fullscreenDialog: true,
        builder: (BuildContext c) => ValueEditorScreen(
          title: tr(f.labelEn),
          unit: f.unit,
          cell: f.cell,
          initial: _value(f.storage),
        ),
      ),
    );
    if (next == null) return;
    // The soil card is the one writer of every number on it: the write goes to
    // the card's key and takes an older copy out, so a project cannot carry two
    // of them.
    setSoilNumber(p, f.storage, next);
    final SaveResult r = await (save ?? context.app.saveProject)(p);
    if (r.ok) onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    return SectionCard(
      title: tr('Soil'),
      subtitle: project == null ? tr('No project open') : tr('Every value and its cell in the sheet'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final SoilField f in kSoilFields) ...<Widget>[
            Pressable(
              onTap: project == null ? null : () => _edit(context, f),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(tr(f.labelEn), style: ts(context, size: 13)),
                          const SizedBox(height: 2),
                          Text(f.cell, style: ts(context, size: 10.5, color: t.faint)),
                          if (_noteFor(f.storage) != null)
                            Text(
                              tr(_noteFor(f.storage)!),
                              style: ts(context, size: 9.5, color: t.warn),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      _value(f.storage) == null
                          ? (f.required ? tr('Not entered') : '—')
                          : _num(_value(f.storage)!, f.decimals),
                      style: ts(
                        context,
                        size: _value(f.storage) == null && f.required ? 12.5 : 15,
                        weight: FontWeight.w600,
                        color: _value(f.storage) == null && f.required ? t.amber : null,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(f.unit, style: ts(context, size: 11, color: t.muted)),
                    if (project != null) ...<Widget>[
                      const SizedBox(width: 6),
                      // chevron_left is declared matchTextDirection: true, so
                      // the RTL layout flips it and the row's arrow points
                      // right - backwards for a reader opening a row. Pinning
                      // LTR here keeps it pointing the way the row opens.
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Icon(Icons.chevron_left, size: 16, color: t.muted),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
          if (project != null && kSoilFields.any((SoilField f) => f.required && _value(f.storage) == null)) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              tr('The footing design does not run until all three are entered'),
              style: ts(context, size: 11.5, color: t.amber),
            ),
          ],
        ],
      ),
    );
  }
}

String _num(double v, int decimals) {
  final String s = v.toStringAsFixed(decimals);
  return s.contains('.') ? s.replaceFirst(RegExp(r'\.?0+$'), '') : s;
}

/// One field, its unit and its cell. Nothing else: the screen exists to write
/// one number and to say where that number lives in the sheet.
class ValueEditorScreen extends StatefulWidget {
  const ValueEditorScreen({
    super.key,
    required this.title,
    required this.unit,
    required this.cell,
    this.initial,
  });

  final String title;
  final String unit;
  final String cell;
  final double? initial;

  @override
  State<ValueEditorScreen> createState() => _ValueEditorScreenState();
}

class _ValueEditorScreenState extends State<ValueEditorScreen> {
  late final TextEditingController _c = TextEditingController(
    text: widget.initial == null ? '' : _num(widget.initial!, 3),
  );
  String? _error;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _commit() {
    final String raw = _c.text.trim();
    if (raw.isEmpty) {
      // An empty field is not a zero. It closes with nothing and the card goes
      // back to an em dash.
      Navigator.of(context).pop<double>();
      return;
    }
    final double? v = double.tryParse(raw.replaceAll(',', '.'));
    if (v == null) {
      setState(() => _error = tr('Not a number'));
      return;
    }
    Navigator.of(context).pop<double>(v);
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(tr('Cell in the sheet: {0}').replaceAll('{0}', widget.cell),
                  style: ts(context, size: 12, color: t.muted)),
              const SizedBox(height: 16),
              TextField(
                controller: _c,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\-]')),
                ],
                decoration: InputDecoration(
                  labelText: widget.title,
                  suffixText: widget.unit,
                  errorText: _error,
                  border: const OutlineInputBorder(),
                ),
                onSubmitted: (_) => _commit(),
              ),
              const SizedBox(height: 20),
              FilledButton(onPressed: _commit, child: Text(tr('Save'))),
            ],
          ),
        ),
      ),
    );
  }
}
