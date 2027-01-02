// What the building has, and what the model has of it.
//
// A bill is only as complete as the list of members it was written against. A
// member the model does not know does not appear as a gap - it does not appear
// at all - so the total reads as complete while it is short. This file is that
// list, in the engine, so the bill can say three things instead of one:
//
//   counted          a number, from the member's own design or geometry
//   short            the member is in the model and has no number, with the why
//   not represented  the model has no such member, so no number could be right
//
// The third is the one that was impossible to say before the list existed, and
// it is the dangerous one: a member that is short shows as a gap in a total, a
// member that is absent shows as nothing.
import 'package:astruct/l10n/l10n.dart';
import 'concrete_quantities.dart';
import 'quantity_reasons.dart';

/// Where one member stands.
///
/// [notInBuilding] is not a gap: the building has no such member, so there is
/// no number to look for. It is separate from [notRepresented], which is a
/// member the building has and the model cannot hold.
enum MemberState { counted, short, notInBuilding, notRepresented }

/// One member of the building, and what the model has of it.
class MemberEntry {
  const MemberEntry({
    required this.id,
    required this.label,
    required this.state,
    this.amountM3,
    this.reason,
  });

  /// Stable key, so a screen or a test can name the member it means.
  final String id;

  /// The member's name, untranslated: the screen puts it through the dictionary.
  final String label;
  final MemberState state;

  /// The number, when the member is counted.
  final double? amountM3;

  /// Why it is short, or why the model cannot represent it. Never a number.
  final String? reason;
}

/// The building's members, and the model's account of them.
class MemberInventory {
  const MemberInventory(this.entries);

  final List<MemberEntry> entries;

  List<MemberEntry> get counted =>
      entries.where((e) => e.state == MemberState.counted).toList();

  List<MemberEntry> get short =>
      entries.where((e) => e.state == MemberState.short).toList();

  List<MemberEntry> get notRepresented =>
      entries.where((e) => e.state == MemberState.notRepresented).toList();

  /// Members the building does not have. Listed so a reader is not left looking
  /// for them, and counted nowhere.
  List<MemberEntry> get notInBuilding =>
      entries.where((e) => e.state == MemberState.notInBuilding).toList();

  /// The three numbers, in the order the bill prints them: counted, short, not
  /// represented. One number would hide the members this list exists for.
  String get summary => tpl(
    'counted: ${counted.length} members · short: ${short.length} · not in this '
        'building: ${notInBuilding.length} · not represented in the model: '
        '${notRepresented.length}',
    'محسوب: \u2066${counted.length}\u2069 عناصر · ناقص: \u2066${short.length}\u2069 · مش في المبنى: '
        '\u2066${notInBuilding.length}\u2069 · غير ممثل في الموديل: '
        '${notRepresented.length}',
    const [],
  );

  /// The members a reader has to be told about, in one sentence: the short ones
  /// by name and why, then the ones the model cannot represent.
  String get note => tpl(
    '${short.isEmpty ? '' : 'short: ${short.map((e) => e.label).join('، ')}. '}'
        '${notRepresented.isEmpty ? '' : 'not represented in the model, so not counted at all: ${notRepresented.map((e) => e.label).join('، ')}'}',
    '${short.isEmpty ? '' : 'ناقص: ${short.map((e) => e.label).join('، ')}. '}'
        '${notRepresented.isEmpty ? '' : 'غير ممثل في الموديل فلا يحسب أصلا: ${notRepresented.map((e) => e.label).join('، ')}'}',
    const [],
  );
}

/// One floor's share of the slab measure, which is what the roof is: the slabs
/// already count it as their top floor.
double? _oneFloorOfSlabs(ConcretePart? slabs, int floors) {
  final v = slabs?.volumeM3;
  if (v == null || floors < 1) return null;
  return v / floors;
}

/// The building's members against the concrete measure.
///
/// The counted and the short ones come from the measure itself - a member is
/// counted because it produced a number, and short because it produced a
/// reason. The members the model cannot represent are listed here by hand, on
/// purpose: a list of what is missing cannot be derived from what is present.
MemberInventory memberInventoryOf(
  ConcreteQuantities concrete, {
  // The ties, when the board has designed them. The list used to say the model
  // has no element for a tie beam, which was true of the model and false of the
  // bill: the ties are designed from the pads and counted. A member the list
  // calls absent while the total carries it is the same lie in the other
  // direction.
  double? tieBeamsM3,
  bool tieBeamsDesigned = false,
  String? tieBeamsReason,
  // The floors the slab measure was multiplied by, so the roof's share of it is
  // one floor and not a second volume.
  int floors = 0,
}) {
  final parts = <String, ConcretePart>{
    for (final p in concrete.parts) p.id: p,
  };
  MemberEntry from(String id, String label) {
    final p = parts[id];
    final designed = p?.designed ?? false;
    // A part that says the building has no such member is not a gap: nothing is
    // missing, and a reader told "short" goes looking for a number that does
    // not exist.
    final absent = p?.missingId == 'pile_cap.not_in_building';
    return MemberEntry(
      id: id,
      // The part's own label, already in the reader's language; the name here
      // is only for a member the measure does not carry.
      label: p?.label ?? tr(label),
      state: designed
          ? MemberState.counted
          : absent
          ? MemberState.notInBuilding
          : MemberState.short,
      amountM3: designed ? p!.volumeM3 : null,
      reason: designed ? null : p?.missing,
    );
  }

  return MemberInventory(<MemberEntry>[
    from('footings_rc', 'Footings'),
    // The neck column is inside the column's own volume: the bottom group runs
    // from the footing up, so it is counted there and is not a line of its own.
    // The neck column is inside the column's own volume: the bottom group runs
    // from the footing up, so it is counted there and is not a line of its own.
    MemberEntry(
      id: 'neck_columns',
      label: tr('Neck columns'),
      state: MemberState.counted,
      reason: tpl(
        'inside the columns: the bottom group runs from the footing up',
        'داخل الأعمدة: المجموعة السفلية تمتد من القاعدة لأعلى',
        const [],
      ),
    ),
    from('columns', 'Columns'),
    from('beams', 'Beams'),
    from('slabs', 'Slabs'),
    from('footings_lean', 'Footings, plain (lean)'),
    from('pile_cap', 'Pile cap'),
    // The stair, from the bill itself: counted when the plan marks a bay, and
    // short with the part's own reason when it does not. This list used to say
    // the stair was not counted and gave a reason that was true of the model
    // and false of the bill once the stair was measured - a member called
    // absent while the total carries it is the same lie in the other direction.
    from('stair', 'Stair'),
    // Members the model has no element for. Named, not measured: a bill that
    // computes something the model does not hold is an invented bill.
    // The roof's slab is the top floor's, at the same thickness: counted, and
    // said so, because a roof poured thicker than the floors is a number the
    // model cannot hold.
    MemberEntry(
      id: 'roof_slab',
      label: tr('Roof slab'),
      state: MemberState.counted,
      // One floor's share of the slab measure: the roof is the top of the slabs
      // this bill counts, so its number is that share and not a second volume.
      // A "counted" entry with no number is the same lie as a zero.
      amountM3: _oneFloorOfSlabs(parts['slabs'], floors),
      reason: tr(
        'inside the slabs: the top floor is counted as a slab at the same '
        'thickness, and the model holds no separate roof',
      ),
    ),
    // The holes are taken out of the slab measure on the floors they pierce, so
    // they are counted as a deduction and not as a member.
    MemberEntry(
      id: 'openings',
      label: tr('Openings'),
      state: MemberState.counted,
      reason: tr('deducted from the slab of every floor they pierce'),
    ),
    MemberEntry(
      id: 'tie_beams',
      label: tr('Tie beams'),
      state: tieBeamsDesigned
          ? MemberState.counted
          : MemberState.notRepresented,
      amountM3: tieBeamsDesigned ? tieBeamsM3 : null,
      reason: tieBeamsDesigned
          ? tr(
              'designed from the pads: the bars, the links and the concrete are '
              'on the bill',
            )
          : tr(
              tieBeamsReason ??
                  'the model has no element for it, so nothing about it is '
                      'counted here',
            ),
    ),
    // One row per member that is in the building and not in the model. The
    // reader counts them and knows the total is short by their amount - which
    // is why a row here is not bookkeeping: without it the number is complete
    // and wrong, and with it the number is incomplete and says so.
    //
    // `drops` and `meydat` were one row: the drops (الأسقاط) and the ground
    // beams (الميدات) are two different members, and a reader looking for the
    // ground beams did not find them inside a label that began with "Drops".
    for (final absent in const <(String, String)>[
      ('drops', 'Drops'),
      ('ground_beams', 'Ground beams (meydat)'),
      ('parapet', 'Parapet'),
      ('water_tank', 'Water tank'),
      ('lift_shaft', 'Lift shaft'),
      ('retaining_walls', 'Retaining walls'),
      ('driveway', 'Driveway and shower tray'),
      ('fences', 'Fences'),
    ])
      MemberEntry(
        id: absent.$1,
        label: tr(absent.$2),
        state: MemberState.notRepresented,
        reason: tpl(
          'the model has no element for it, so nothing about it is counted '
              'here',
          'الموديل ليس فيه عنصر له، فلا يحسب منه شيء هنا',
          const [],
        ),
      ),
    // The backfill has its own sentence in the vocabulary - the reason table
    // already says what stops it - so the row names the state and prints the
    // table's sentence rather than a second one written here. Two sentences for
    // one state is how a reader ends up with two different stories about one
    // missing number.
    MemberEntry(
      id: 'backfill',
      label: tr('Backfill'),
      state: MemberState.notRepresented,
      reason: tr(
        quantityReasonById('earthwork.no_backfill')?.text ??
            'no footing has been designed, so there is no pit to backfill',
      ),
    ),
  ]);
}
