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
import '../../input/text/l10n.dart';
import 'concrete_quantities.dart';

/// Where one member stands.
enum MemberState { counted, short, notRepresented }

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

  /// The three numbers, in the order the bill prints them: counted, short, not
  /// represented. One number would hide the members this list exists for.
  String get summary => tpl(
    'counted: ${counted.length} members · short: ${short.length} · not '
        'represented in the model: ${notRepresented.length}',
    'محسوب: ${counted.length} عناصر · ناقص: ${short.length} · غير ممثَّل في '
        'الموديل: ${notRepresented.length}',
    const [],
  );

  /// The members a reader has to be told about, in one sentence: the short ones
  /// by name and why, then the ones the model cannot represent.
  String get note => tpl(
    '${short.isEmpty ? '' : 'short: ${short.map((e) => e.label).join('، ')}. '}'
        '${notRepresented.isEmpty ? '' : 'not represented in the model, so not counted at all: ${notRepresented.map((e) => e.label).join('، ')}'}',
    '${short.isEmpty ? '' : 'ناقص: ${short.map((e) => e.label).join('، ')}. '}'
        '${notRepresented.isEmpty ? '' : 'غير ممثَّل في الموديل فلا يُحسب أصلاً: ${notRepresented.map((e) => e.label).join('، ')}'}',
    const [],
  );
}

/// The building's members against the concrete measure.
///
/// The counted and the short ones come from the measure itself - a member is
/// counted because it produced a number, and short because it produced a
/// reason. The members the model cannot represent are listed here by hand, on
/// purpose: a list of what is missing cannot be derived from what is present.
MemberInventory memberInventoryOf(ConcreteQuantities concrete) {
  final parts = <String, ConcretePart>{
    for (final p in concrete.parts) p.id: p,
  };
  MemberEntry from(String id, String label) {
    final p = parts[id];
    final designed = p?.designed ?? false;
    return MemberEntry(
      id: id,
      // The part's own label, already in the reader's language; the name here
      // is only for a member the measure does not carry.
      label: p?.label ?? tr(label),
      state: designed ? MemberState.counted : MemberState.short,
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
    // The stair is in the model as a cell and is designed by
    // `lib/engine/design/stair/`, but nothing builds a stair from the model and
    // no stair reaches the bill: in the model, not counted.
    MemberEntry(
      id: 'stairs',
      label: tr('Stair'),
      state: MemberState.short,
      reason: tpl(
        'the model holds the stair cell and the engine designs a flight, but '
            'no stair is built from the model and none reaches the bill',
        'الموديل فيه خلية السلم والمحرك يصمّم قلبة، لكن لا سلم يُبنى من الموديل '
            'ولا يصل إلى الحصر',
        const [],
      ),
    ),
    // Members the model has no element for. Named, not measured: a bill that
    // computes something the model does not hold is an invented bill.
    // Not a member every building has, and the model cannot say whether this
    // one does: a beam with a free end is carried as a span between two
    // supports, so a balcony is designed as if it were supported and takes no
    // root moment. It is printed as its own line because a bill that cannot
    // tell must not read as a bill that checked.
    MemberEntry(
      id: 'cantilever',
      label: tr('Cantilevers'),
      state: MemberState.notRepresented,
      reason: tpl(
        'the model has no field for a free end, so a cantilever is carried as a '
            'span between two supports and takes no root moment; it cannot say '
            'whether the drawing has one',
        'الموديل ليس فيه حقل للنهاية الحرة، فالكابولي يُحمل كبحر بين سندين ولا '
            'يأخذ عزم جذر؛ ولا يستطيع أن يقول إن كان الرسم فيه كابولي',
        const [],
      ),
    ),
    for (final absent in const <(String, String)>[
      ('tie_beams', 'Tie beams'),
      ('parapet', 'Parapet'),
      ('water_tank', 'Water tank'),
      ('lift_shaft', 'Lift shaft'),
      ('retaining_walls', 'Retaining walls'),
    ])
      MemberEntry(
        id: absent.$1,
        label: tr(absent.$2),
        state: MemberState.notRepresented,
        reason: tpl(
          'the model has no element for it, so nothing about it is counted '
              'here',
          'الموديل ليس فيه عنصر له، فلا يُحسب منه شيء هنا',
          const [],
        ),
      ),
  ]);
}
