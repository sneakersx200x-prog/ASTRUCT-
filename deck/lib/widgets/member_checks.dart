// What a member's own design says about it, on the member's page.
//
// A page that carries the section and the volume and stops there is a page of
// dimensions, not of details: the numbers an engineer opens a member for are
// the ones its design was judged on - the pressure against the allowable, the
// punching depth against the one the check asks for, the bars and their
// anchorage. Every figure here is the engine's own field on that member's
// result; nothing is divided out of a total and nothing is recomputed.
//
// A member whose checks the engine does not keep says so in words on the page
// rather than showing an empty block.
import 'package:astruct/l10n/l10n.dart';

import '../data/models.dart' show fmtNum;
import '../engine/design/column/column_engine.dart';
import '../engine/design/foundation/footing_engine.dart';
import '../engine/design/schedule/schedule_engine.dart';
import '../engine/design/slab/slab_schedule.dart';
import 'concrete_members_list.dart' show MemberField;

/// A column group's checks, from its own design.
List<MemberField> columnChecks(ColumnGroupResult g) {
  return <MemberField>[
    MemberField(
      tr('Axial utilisation (of 1.00)'),
      g.axialUtil.toStringAsFixed(2),
    ),
    MemberField(
      tr('Bending utilisation (of 1.00)'),
      g.bendingUtil.toStringAsFixed(2),
    ),
    MemberField(
      tr('Slenderness'),
      g.slenderness.ratio.toStringAsFixed(1),
      // The cap carries the table and the page it is printed on: a limit
      // with no clause beside it is a number the reader cannot check.
      note: trf('the cap for this case is {0}',
          <String>[g.slenderness.maxLimit.toStringAsFixed(0)]),
    ),
    MemberField(
      tr('Steel percentage'),
      '${g.steelPct.toStringAsFixed(2)} %',
      note: trf('the code allows up to {0} %',
          <String>[g.steelMaxPct.toStringAsFixed(0)]),
    ),
    MemberField(
      tr('Axial capacity'),
      '${fmtNum(g.pCapKN)} kN',
      note: trf('the demand is {0} kN', <String>[fmtNum(g.pdKN)]),
    ),
    MemberField(
      tr(g.uplift.nameKey),
      g.uplift.verdict.label(),
      note: g.uplift.note(),
    ),
    MemberField(tr('Main bars'), g.barLayout),
    MemberField(
      tr('Stirrups'),
      'Φ${g.stirrupDiaMm.toStringAsFixed(0)} @ '
      '${g.stirrupMidMm.toStringAsFixed(0)} / '
      '${g.stirrupEndMm.toStringAsFixed(0)} mm',
    ),
  ];
}

/// A footing's checks, from its own design: the pressure against the soil's
/// allowable, and the three depths against the one the thickness satisfies.
List<MemberField> footingChecks(FootingResult f) {
  final String required = trf('the depth the check needs is {0} mm',
      <String>[f.dRequired.toStringAsFixed(0)]);
  return <MemberField>[
    MemberField(
      tr('Maximum pressure'),
      '${f.maxPressure.toStringAsFixed(1)} kPa',
      // The two numbers side by side, and the word when the first is over the
      // second: a pressure printed beside its allowable without saying which
      // way it went is a row the reader has to compare himself.
      note: f.maxPressure > f.netAllowable
          ? trf('above the net allowable of {0} kPa',
              <String>[f.netAllowable.toStringAsFixed(1)])
          : trf('the net allowable is {0} kPa',
              <String>[f.netAllowable.toStringAsFixed(1)]),
    ),
    MemberField(
      tr('Punching depth'),
      '${f.dPunching.toStringAsFixed(0)} mm',
      note: required,
    ),
    MemberField(
      tr('Shear depth'),
      '${f.dShear.toStringAsFixed(0)} mm',
      note: required,
    ),
    MemberField(
      tr('Flexure depth'),
      '${f.dFlexure.toStringAsFixed(0)} mm',
      note: required,
    ),
    // The pad's lift-off: its own state, never a number invented for it.
    MemberField(
      tr(f.uplift.nameKey),
      f.uplift.verdict.label(),
      note: f.uplift.note(),
    ),
  ];
}

/// A beam line's checks, from the schedule row that designs it. The row is the
/// line, not the span: one row carries the bars of all its spans.
List<MemberField> beamChecks(ScheduleRow r) {
  return <MemberField>[
    MemberField(tr('Bottom bars'), r.bottomBars),
    MemberField(tr('Top bars'), r.topBars),
    MemberField(tr('Stirrups'), r.stirrups),
    MemberField(
      tr('Required anchorage'),
      '${fmtNum(r.ldRequiredMm)} mm',
      note: r.anchorage,
    ),
  ];
}

/// A panel's checks: the four bar marks the schedule gives it, with the number
/// of bars, the cut length and the weight of each.
List<MemberField> slabChecks(List<SlabMark> marks, String panel) {
  final List<MemberField> out = <MemberField>[];
  for (final SlabMark m in marks) {
    if (m.panel != panel) continue;
    final SlabScheduleRow row = m.row;
    if (row is SlabBarRow) {
      out.add(MemberField(
        '${row.mark} · ${tr(row.role)}',
        row.bar.call,
        note: trf('{0} bars, {1} mm cut, {2} kg', <String>[
          '${row.number}',
          row.cutMm.toStringAsFixed(0),
          row.weightKg.toStringAsFixed(1),
        ]),
      ));
    } else if (row is SlabNotDesignedRow) {
      out.add(MemberField(
        row.mark,
        '—',
        note: trf('needs {0} mm²/m and the schedule gives {1} mm²/m', <String>[
          row.requiredMm2.toStringAsFixed(0),
          row.providedMm2.toStringAsFixed(0),
        ]),
      ));
    }
  }
  return out;
}
