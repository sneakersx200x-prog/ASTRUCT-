// The code tables the app's calculations read, with the page each was read on.
//
// A number in a design that came out of a table is only as good as the table it
// came from: this page prints the rows the engines hold, the way the code states
// them, and the printed page beside each one. The live load table is the one the
// loads module reads (ECP 201/2011 table 4-1); the mortar mixes and the brick
// types are the ones the quantities module reads.
//
// The page prints the table and nothing else. It computes no load and picks no
// row: a row is the engineer's to choose, and the engine that reads the table is
// where that choice is recorded.
import 'package:flutter/material.dart';

import '../../design/sheet_value.dart';
import '../../engine/input/loads/live_load_table.dart';
import '../../engine/input/materials/material_tables.dart';
import '../../l10n/l10n.dart';
import '../../state/app_state.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/section_card.dart';

class CodeTablesScreen extends StatelessWidget {
  const CodeTablesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        SectionCard(
          title: tr('CODE TABLES'),
          subtitle: tr('the tables the calculations read, and the page each was read on'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(pickText(LiveLoadTable.sourceAr, LiveLoadTable.sourceEn),
                  style: ts(context, size: 12, color: t.muted)),
              const SizedBox(height: 8),
              _group(context, 'Roofs', LiveLoadTable.roofs),
              _group(context, 'Residential', LiveLoadTable.residential),
              _group(context, 'Administrative', LiveLoadTable.administrative),
              _group(context, 'Hospitals', LiveLoadTable.hospitals),
              _group(context, 'Schools', LiveLoadTable.schools),
              const SizedBox(height: 8),
              Text(pickText(LiveLoadTable.footnoteAr, LiveLoadTable.footnoteEn),
                  style: ts(context, size: 11.5, color: t.faint)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: tr('Mortar mixes'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (final MortarMix m in MortarMix.all)
                SheetValue(
                  label: tr(m.label),
                  value: m.cementKgM3.toStringAsFixed(0),
                  unit: 'kg/m³',
                  source: '${tr('sand per cubic metre')} '
                      '${m.sandM3PerM3.toStringAsFixed(3)} m³',
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: tr('Brick types'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (final BrickType b in BrickType.all)
                SheetValue(
                  label: tr(b.label),
                  value: b.densityKnM3.toStringAsFixed(0),
                  unit: 'kN/m³',
                  source: '${b.lengthMm.toStringAsFixed(0)} × '
                      '${b.widthMm.toStringAsFixed(0)} × '
                      '${b.heightMm.toStringAsFixed(0)} mm · '
                      '${tr('the mortar joint')} ${b.jointMm.toStringAsFixed(0)} mm · '
                      '${tr('bricks per cubic metre')} '
                      '${b.bricksPerM3.toStringAsFixed(1)}',
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          tr('These are the tables the app reads. A table it does not read is '
              'not printed here, because a row nobody computes with is a row a '
              'reader would take for a design decision the app makes.'),
          style: ts(context, size: 11.5, color: t.faint),
        ),
      ],
    );
  }

  Widget _group(BuildContext context, String title, List<LiveLoadRow> rows) {
    final AppTokens t = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // The group's title is a formula, not a sentence: trKey.
          Text(trKey(title), style: ts(context, size: 12.5, weight: FontWeight.w600)),
          for (final LiveLoadRow r in rows)
            SheetValue(
              label: pickText(r.ar, r.en),
              value: _load(r),
              unit: 'kN/m2',
              state: _state(r),
              source: '${tr('the page')} ${r.page}',
            ),
        ],
      ),
    );
  }

  /// The row's figure as the table states it. A range stays a range and a load
  /// per metre of height stays one: collapsing either into a single number here
  /// would be the page taking a decision the code leaves to the engineer.
  static String _load(LiveLoadRow r) {
    final double? v = r.value;
    final double? lo = r.min;
    final double? hi = r.max;
    switch (r.kind) {
      case LiveLoadKind.range:
        if (lo == null || hi == null) return SheetValue.missingValue;
        return '${lo.toStringAsFixed(2)} - ${hi.toStringAsFixed(2)}';
      case LiveLoadKind.perMetreHeight:
      case LiveLoadKind.single:
      case LiveLoadKind.atLeast:
        if (v == null) return SheetValue.missingValue;
        return v.toStringAsFixed(2);
    }
  }

  static String? _state(LiveLoadRow r) => switch (r.kind) {
    LiveLoadKind.range => tr('a range, and the engineer picks inside it'),
    LiveLoadKind.perMetreHeight => tr('per metre of height'),
    LiveLoadKind.atLeast => tr('a floor: the value may be raised, not lowered'),
    LiveLoadKind.single => null,
  };
}
