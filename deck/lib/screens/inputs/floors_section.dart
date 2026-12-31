// المناسيب — the two storey heights the design is built on, and the cell each
// one comes from.
//
// The project holds one height per storey (model.storeyHeights), and the frame
// solver reads that list; there is no second copy anywhere. So this card reads
// the list and writes the list: the ground row is storey 0, the typical row is
// every storey above it. When those upper storeys disagree the row does not
// pick one of them and print it as "the" typical height - it says they differ,
// because a number there would be a value nobody typed.
import 'package:flutter/material.dart';

import '../../engine/input/project/project.dart';
import '../../l10n/l10n.dart';
import '../../state/app_state.dart';
import '../../state/project_store.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/pressable.dart';
import '../../widgets/section_card.dart';
import 'soil_section.dart';

class FloorsSection extends StatelessWidget {
  const FloorsSection({super.key, required this.project, this.save, this.onChanged});

  final Project? project;
  final Future<SaveResult> Function(Project)? save;
  final VoidCallback? onChanged;

  List<double> get _heights =>
      project?.numbers('model', 'storeyHeights', const <double>[]) ?? const <double>[];

  /// The height of storey 0, or null when the project holds no heights.
  double? get _ground {
    final List<double> h = _heights;
    return h.isEmpty ? null : h.first;
  }

  /// The height every storey above the ground shares, or null when they differ
  /// or there are none. Null means the card must not print a number.
  double? get _typical {
    final List<double> h = _heights;
    if (h.length < 2) return null;
    final double first = h[1];
    for (int i = 2; i < h.length; i++) {
      if (h[i] != first) return null;
    }
    return first;
  }

  /// The storeys above the ground, grouped by height and printed with how many
  /// storeys carry each: '3.00 x 3 . 3.20 x 1'. A card that says only "they
  /// differ" leaves the reader unable to see how, which is the thing he came
  /// for. Most common first.
  String get _typicalGroups {
    final List<double> h = _heights;
    final Map<double, int> counts = <double, int>{};
    for (int i = 1; i < h.length; i++) {
      counts[h[i]] = (counts[h[i]] ?? 0) + 1;
    }
    final List<double> keys = counts.keys.toList()
      ..sort((double a, double b) {
        final int byCount = counts[b]!.compareTo(counts[a]!);
        return byCount != 0 ? byCount : a.compareTo(b);
      });
    final String groups =
        keys.map((double v) => '${v.toStringAsFixed(2)} \u00d7 ${counts[v]}').join(' \u00b7 ');
    // A number-and-sign string in an Arabic paragraph gets its parts reordered
    // by the bidi algorithm: '3.00 x 3 . 3.20 x 1' comes out with the groups
    // swapped. LRI around the whole expression keeps it reading left to right.
    return '\u2066$groups\u2069';
  }

  bool get _typicalDiffers {
    final List<double> h = _heights;
    if (h.length < 2) return false;
    final double first = h[1];
    for (int i = 2; i < h.length; i++) {
      if (h[i] != first) return true;
    }
    return false;
  }

  Future<void> _write(
    BuildContext context,
    Project p,
    bool ground,
    double v,
  ) async {
    final List<double> h = List<double>.of(p.numbers('model', 'storeyHeights', const <double>[]));
    if (ground) {
      // Storey 0 only. Padding the upper storeys from this number would be a
      // value nobody typed, which is the defect this card exists to avoid.
      if (h.isEmpty) {
        h.add(v);
      } else {
        h[0] = v;
      }
    } else {
      final int storeys = (p.modules['model']?['floors'] as num?)?.toInt() ?? 0;
      final int last = storeys > h.length ? storeys : h.length;
      for (int i = 1; i < (last < 2 ? 2 : last); i++) {
        if (i < h.length) {
          h[i] = v;
        } else {
          h.add(v);
        }
      }
    }
    p.setValue('model', 'storeyHeights', h);
    final SaveResult r = await (save ?? context.app.saveProject)(p);
    if (r.ok) onChanged?.call();
  }

  Future<void> _edit(BuildContext context, {required bool ground}) async {
    final Project? p = project;
    if (p == null) return;
    final double? next = await Navigator.of(context).push<double>(
      MaterialPageRoute<double>(
        fullscreenDialog: true,
        builder: (BuildContext c) => ValueEditorScreen(
          title: tr(ground ? 'Ground storey height' : 'Typical storey height'),
          unit: 'm',
          cell: ground ? 'Inputs!C23' : 'Inputs!C24',
          initial: ground ? _ground : _typical,
        ),
      ),
    );
    if (next == null) return;
    await _write(context, p, ground, next);
  }

  /// Whether the ground slab rests on the ground. `model/slabOnGround` is read
  /// as `== 1` and decides which shrinkage mesh the slab checks ask for; absent
  /// reads as suspended, which is what an elevated floor is, and a slab on grade
  /// is the case that has to say so. This is its only writer.
  bool get _onGround =>
      project?.maybeNumber('model', 'slabOnGround') == 1;

  Future<void> _setOnGround(BuildContext context, bool onGround) async {
    final Project? p = project;
    if (p == null) return;
    p.setValue('model', 'slabOnGround', onGround ? 1 : 0);
    final SaveResult r = await (save ?? context.app.saveProject)(p);
    if (r.ok) onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final bool has = _heights.isNotEmpty;
    return SectionCard(
      title: tr('Storey heights'),
      subtitle: project == null
          ? tr('No project open')
          : !has
              ? tr('Storey heights not entered')
              // The heights are in. A building of one storey has no typical
              // storey, and a subtitle that says "not entered" over entered
              // heights is a sentence that contradicts its own card.
              : _typical == null && !_typicalDiffers
                  ? tr('One storey: there is no typical storey to state')
                  : tr('One height per storey, and the cell each comes from'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _row(
            context,
            t,
            labelEn: 'Ground storey height',
            cell: 'Inputs!C23',
            // A height nobody entered is a missing input, and the word for it
            // is the one every other empty field on this screen uses.
            value: _ground == null ? tr('not set') : _ground!.toStringAsFixed(2),
            onTap: project == null ? null : () => _edit(context, ground: true),
          ),
          _row(
            context,
            t,
            labelEn: 'Typical storey height',
            cell: 'Inputs!C24',
            // A project with one storey has no typical storey: the list holds
            // the ground height alone, `_typical` is null, and falling back to
            // `_heights.first` printed the ground height in the typical row -
            // a number nobody typed for a storey that does not exist.
            // Three states, three words. No heights at all is an input that is
            // missing: "not set". A one-storey building has no typical storey:
            // that is a fact about the building, not a field left empty, so it
            // says "not there" - a dash said neither, and the subtitle said
            // "not entered" over a card whose heights were entered.
            value: !has
                ? tr('not set')
                : _typicalDiffers
                    ? _typicalGroups
                    : _typical == null
                        ? tr('not there')
                        : _typical!.toStringAsFixed(2),
            small: _typicalDiffers,
            onTap: project == null ? null : () => _edit(context, ground: false),
          ),
          // The ground slab's bearing: a fact about the building like the
          // storey heights above, asked once and stored once.
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(tr('Ground slab on ground'),
                      style: ts(context, size: 13)),
                ),
                // The two chips wrapped in a Wrap, not laid side by side: the
                // Arabic labels are wider than the English ones, and at 390
                // the pair overflowed the row by 4 pixels - stripes in debug,
                // a clipped chip in release. A Wrap puts the second chip on
                // its own line when the width runs out instead of overflowing.
                Flexible(
                  child: Wrap(
                    spacing: 6,
                    alignment: WrapAlignment.end,
                    children: <Widget>[
                      ChoiceChip(
                        label: Text(tr('on ground')),
                        selected: _onGround,
                        onSelected: project == null
                            ? null
                            : (_) => _setOnGround(context, true),
                      ),
                      ChoiceChip(
                        label: Text(tr('suspended')),
                        selected: !_onGround,
                        onSelected: project == null
                            ? null
                            : (_) => _setOnGround(context, false),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context,
    AppTokens t, {
    required String labelEn,
    required String cell,
    required String value,
    required VoidCallback? onTap,
    bool small = false,
  }) {
    return Pressable(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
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
            const SizedBox(width: 10),
            Text(value, style: ts(context, size: small ? 12.5 : 15, weight: FontWeight.w600)),
            const SizedBox(width: 4),
            Text('m', style: ts(context, size: 11, color: t.muted)),
            if (onTap != null) ...<Widget>[
              const SizedBox(width: 6),
              // chevron_left is declared matchTextDirection: true, so the RTL
              // layout flips it; pinned LTR it points the way a row opens.
              Directionality(
                textDirection: TextDirection.ltr,
                child: Icon(Icons.chevron_left, size: 16, color: t.muted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

String _num3(double v) {
  final String s = v.toStringAsFixed(2);
  return s.contains('.') ? s.replaceFirst(RegExp(r'\.?0+$'), '') : s;
}
