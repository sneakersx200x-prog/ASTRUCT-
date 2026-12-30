// One number of the building, typed where its result is read.
//
// The column side belongs on the columns screen and the beam width on the beams
// screen, because that is where the user sees what the number does. A number
// typed on a settings page and read three screens away is a number nobody can
// connect to its result.
//
// The value is stored in the model's own unit (metres) and typed in the unit a
// person measures in (millimetres). The conversion lives here, once, so the two
// screens cannot disagree about it.
import 'package:flutter/material.dart';

import '../engine/input/project/project.dart';
import '../l10n/l10n.dart';
import '../state/app_state.dart';
import '../state/project_store.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

class ModelSizeField extends StatefulWidget {
  const ModelSizeField({
    super.key,
    required this.label,
    required this.module,
    required this.keyName,
    required this.project,
    this.factor = 1000,
    this.onSaved,
    this.save,
  });

  final String label;
  final String module;
  final String keyName;
  final Project? project;

  /// The typed unit against the stored one: 1000 for millimetres against metres.
  final double factor;

  final VoidCallback? onSaved;
  final Future<SaveResult> Function(Project)? save;

  @override
  State<ModelSizeField> createState() => _ModelSizeFieldState();
}

class _ModelSizeFieldState extends State<ModelSizeField> {
  late final TextEditingController _c;

  @override
  void initState() {
    super.initState();
    final double? stored = widget.project?.numberAt(StorageKey.of(widget.module, widget.keyName)!);
    _c = TextEditingController(
      text: stored == null ? '' : _plain(stored * widget.factor),
    );
  }

  static String _plain(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _write(String raw) {
    final Project? p = widget.project;
    setState(() {});
    if (p == null) return;
    final double? typed = double.tryParse(raw.trim().replaceAll(',', '.'));
    if (typed == null || typed <= 0) {
      p.take(StorageKey.of(widget.module, widget.keyName)!);
    } else {
      p.put(StorageKey.of(widget.module, widget.keyName)!, typed / widget.factor);
    }
    // A size typed here is a building that has to be designed again: the pages
    // that cache a design are told, so their numbers are this project's.
    context.app.noteValueWritten();
    final Future<SaveResult> Function(Project) writer = widget.save ?? ProjectStore().save;
    writer(p);
    widget.onSaved?.call();
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final bool empty = _c.text.trim().isEmpty;
    return Row(
      children: <Widget>[
        Expanded(child: Text(widget.label, style: ts(context, size: 12.5))),
        SizedBox(
          width: 96,
          child: TextField(
            controller: _c,
            textAlign: TextAlign.center,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: ts(context, size: 13.5, weight: FontWeight.w600, color: empty ? t.amber : null),
            decoration: InputDecoration(
              isDense: true,
              // The field's underline is drawn at the baseline plus the font's
              // descent, and an Arabic hint at 1.5 has descenders below it: the
              // line ran through «مش محدد» and read as a dash inside the word.
              // The padding puts the rule under the text where it belongs.
              contentPadding: const EdgeInsets.only(top: 4, bottom: 10),
              hintText: tr('not defined'),
              hintStyle: ts(context, size: 11, color: t.amber),
            ),
            onChanged: _write,
          ),
        ),
        const SizedBox(width: 6),
        SizedBox(
          width: 34,
          child: Text(tr('mm'), style: ts(context, size: 11, color: t.faint)),
        ),
      ],
    );
  }
}
