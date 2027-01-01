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
import '../engine/input/tools/number_input.dart';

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
    this.showHint = true,
  });

  final String label;
  final String module;
  final String keyName;
  final Project? project;

  /// The typed unit against the stored one: 1000 for millimetres against metres.
  final double factor;

  /// Whether an empty field says so inside itself.
  ///
  /// Off where the field sits beside a list that already says it: the plaster
  /// row is a type (a list, which says "not chosen" and needs the word) and a
  /// thickness (a number beside its unit, where an empty box with مم after it
  /// already reads as empty). A hint there is a word that disappears on the
  /// first keystroke, which is the worst place to put a fact.
  final bool showHint;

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
    final double? stored = widget.project?.maybeNumber(widget.module, widget.keyName);
    _c = TextEditingController(
      text: stored == null ? '' : _plain(stored * widget.factor),
    );
  }

  static String _plain(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  /// The stored number, filled in when the project arrives.
  ///
  /// The controller is built once, in `initState`, from the project the field
  /// was born with. A page that draws its fields before the project is open
  /// builds them against null, and the field then keeps the empty text it was
  /// born with: the key is in the project, the page prints "not defined", and
  /// what the screen saved is not what the screen reads. The beam width was the
  /// smallest case of it - `model/beamWidthM` written by this same field and
  /// read back by this same field, printing «Beam width — not defined» with the
  /// value in the file.
  ///
  /// Only a change of project, module or key refills it, so a number being
  /// typed is never overwritten by a rebuild.
  @override
  void didUpdateWidget(ModelSizeField old) {
    super.didUpdateWidget(old);
    if (old.project == widget.project &&
        old.module == widget.module &&
        old.keyName == widget.keyName) {
      return;
    }
    final double? stored = widget.project?.maybeNumber(widget.module, widget.keyName);
    final String next = stored == null ? '' : _plain(stored * widget.factor);
    if (next != _c.text) _c.text = next;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _write(String raw) {
    final Project? p = widget.project;
    setState(() {});
    if (p == null) return;
    final double? typed = parseFieldNumber(raw.trim().replaceAll(',', '.'));
    if (typed == null || typed <= 0) {
      p.clear(widget.module, widget.keyName);
    } else {
      p.setValue(widget.module, widget.keyName, typed / widget.factor);
    }
    // A size typed here is a building that has to be designed again: the pages
    // that cache a design are told, so their numbers are this project's.
    context.app.noteValueWritten();
    // The app's own store: a store made here would carry its own write chain,
    // and two chains writing one file is the race that fails the second save.
    final Future<SaveResult> Function(Project) writer =
        widget.save ?? context.app.store.save;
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
              hintText: widget.showHint ? tr('not defined') : null,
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
