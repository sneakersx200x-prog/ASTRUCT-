// الحوائط — the numbers a wall design needs, and the ones it is still waiting
// for.
//
// The wall engine was written and nothing called it, because nothing supplied
// k_a, cb_d, the distributed steel or the steel ratio. This card supplies them:
// it writes the project's `walls` module, and the design reads the same module
// through `wallsInputsOf`. One source, read by the screen and by the design.
//
// A field the engineer has not entered prints «مش مدخل» and never a zero. A
// wall designed on a zero k_a carries no moment, and the sheet printed from it
// says the wall is fine.
import 'package:flutter/material.dart';

import '../../engine/input/project/project.dart';
import '../../l10n/l10n.dart';
import '../../state/app_state.dart';
import '../../state/project_store.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/section_card.dart';
import 'soil_section.dart';

/// One number the wall design reads, and where it comes from.
class WallField {
  const WallField(this.key, this.labelEn, this.unit, this.clause);

  final String key;
  final String labelEn;
  final String unit;

  /// The clause or table the number belongs to, printed beside it.
  final String clause;
}

const List<WallField> wallFields = <WallField>[
  WallField('ka', 'k_a', '', 'Tables C12'),
  WallField('cbd', 'cb_d', '', 'Loads C14'),
  WallField('verticalBarMm', 'Vertical bar', 'mm', '6-8-3-3-1 (ب)'),
  WallField('verticalSpacingMm', 'Vertical spacing', 'mm', '6-8-3-3-1 (ب)'),
  WallField('horizontalBarMm', 'Horizontal bar', 'mm', '6-8-3-3-2 (ب)'),
  WallField('horizontalSpacingMm', 'Horizontal spacing', 'mm', '6-8-3-3-2 (ب)'),
  WallField('rhoPct', 'Steel ratio', '%', '6-5-2-2-1'),
];

class WallsSection extends StatelessWidget {
  const WallsSection({
    super.key,
    required this.project,
    this.save,
    this.onChanged,
  });

  final Project? project;
  final Future<SaveResult> Function(Project)? save;
  final VoidCallback? onChanged;

  double? _value(String key) =>
      project?.value<num>('walls', key)?.toDouble();

  List<String> get _missing => <String>[
        for (final WallField f in wallFields)
          if (_value(f.key) == null) f.labelEn,
      ];

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    return SectionCard(
      title: tr('Walls'),
      subtitle: project == null
          ? tr('No project open')
          : _missing.isEmpty
              ? tr('The wall design reads these, and nothing else')
              : '${tr('Not entered')}: ${_missing.join(' · ')}'
                  '\n${tr('the design does not run until they are entered')}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final WallField f in wallFields)
            _row(context, t, f),
          const SizedBox(height: 8),
          Text(
            'الحوائط مش بتتحسب غير لما كل الأرقام دي تكون مدخلة، '
            'والفحص بيقول اسم الناقص مش رقم افتراضي.',
            style: ts(context, size: 12, color: t.muted),
          ),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, AppTokens t, WallField f) {
    final double? v = _value(f.key);
    return InkWell(
      onTap: project == null ? null : () => _edit(context, f),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(f.labelEn, style: ts(context, size: 14)),
                  // The clause as one left-to-right unit: `6-8-3-3-1 (ب)` is a
                  // Latin reference followed by an Arabic letter, and in a
                  // right-to-left paragraph it printed as `(ب) 1-3-3-8-6`.
                  Text(ltrRefs(f.clause),
                      style: ts(context, size: 11, color: t.muted)),
                ],
              ),
            ),
            Text(
              v == null
                  ? 'مش مدخل'
                  : '${v.toStringAsFixed(v == v.roundToDouble() ? 0 : 2)}'
                      '${f.unit.isEmpty ? '' : ' ${f.unit}'}',
              style: ts(
                context,
                size: 14,
                color: v == null ? t.muted : null,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _edit(BuildContext context, WallField f) async {
    final Project? p = project;
    if (p == null) return;
    final double? next = await Navigator.of(context).push<double>(
      MaterialPageRoute<double>(
        fullscreenDialog: true,
        builder: (BuildContext c) => ValueEditorScreen(
          title: f.labelEn,
          unit: f.unit,
          cell: ltrRefs(f.clause),
          initial: _value(f.key),
        ),
      ),
    );
    if (next == null) return;
    p.modules['walls'] ??= <String, dynamic>{};
    p.modules['walls']![f.key] = next;
    // The app's own store, not a new one: a second store has a second write
    // chain, and two chains on one file is the race the store warns about.
    final Future<SaveResult> Function(Project) writer =
        save ?? context.app.store.save;
    final SaveResult r = await writer(p);
    if (r.ok) onChanged?.call();
  }
}
