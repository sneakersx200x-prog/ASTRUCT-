// The concrete and the steel of one family of the building, member by member,
// read off the bill the reading already built.
//
// The report printed one sheet per element type and neither of the two numbers
// an engineer reads first: how much concrete the family is, and how much steel
// it carries. A set that shows every column's bars and no tonnage is a set a
// client cannot price, and the bill held both figures the whole time - so
// nothing here measures anything. The family's total is the bill's own line
// ([QuantityBoard.concreteM3] is the sum of its parts, and a part is one
// family), and a member's figure is the row the bill already keeps for it.
//
// The rule the two columns are built on: a member the bill weighs one by one
// prints its own number; a member it weighs as part of one line - the ties, the
// cap, a stair - prints nothing and says so, because a zero in that cell reads
// as a member measured and found empty, which is a different fact about a
// building.
import 'concrete_rows.dart';
import 'quantity_board.dart';

/// One member's two quantities, as a sheet prints them.
///
/// A null is not a zero: it means the bill keeps no figure of its own for this
/// member, and the sheet prints a word instead of a number.
class MemberQuantity {
  const MemberQuantity({this.concreteM3, this.steelKg});

  /// The member's concrete, m3, or null when the bill keeps no row for it.
  final double? concreteM3;

  /// The member's steel, kg, before the allowance the bill applies once over
  /// the whole building. Null when the bill keeps no row for it.
  final double? steelKg;
}

/// A family's concrete and steel: the bill's own lines for the family, and the
/// figures it holds for the members under them.
class FamilyQuantities {
  const FamilyQuantities({
    required this.byMember,
    required this.concreteM3,
    required this.steelKg,
  });

  /// The members the bill keeps a figure for, by the sheet's key for the
  /// member. A member the bill does not weigh one by one is absent, and so is
  /// one whose design is missing; [of] answers both with an empty
  /// [MemberQuantity], and the cell prints the word rather than a zero.
  final Map<String, MemberQuantity> byMember;

  /// The bill's line for the family, m3. Null when the bill has no line for it
  /// or refused a partial measure - never zero in place of a number.
  final double? concreteM3;

  /// The bill's line for the family, kg.
  final double? steelKg;

  /// The member behind one row, or an empty quantity when the bill keeps none.
  MemberQuantity of(String? key) => key == null
      ? const MemberQuantity()
      : byMember[key] ?? const MemberQuantity();
}

/// The two quantities of one family, from the bill and the rows it keeps.
///
/// [concreteByMember] and [steelByMember] are the members the sheet prints, by
/// the sheet's own key, with null where the bill keeps no figure for that
/// member. They are passed in rather than derived here because only the sheet
/// knows which row is which member; the totals are read from the bill, so the
/// number on the sheet and the number on the bill cannot be two numbers.
FamilyQuantities familyQuantitiesOf({
  required QuantityBoard? board,
  required String concretePartId,
  required String steelElement,
  required Map<String, double?> concreteByMember,
  required Map<String, double?> steelByMember,
}) {
  final Set<String> keys = <String>{
    ...concreteByMember.keys,
    ...steelByMember.keys,
  };
  return FamilyQuantities(
    byMember: <String, MemberQuantity>{
      for (final String k in keys)
        k: MemberQuantity(
          concreteM3: concreteByMember[k],
          steelKg: steelByMember[k],
        ),
    },
    concreteM3: _lineAmount(board, 'concrete', concretePartId),
    steelKg: _lineAmount(board, 'steel', _steelLineId(steelElement)),
  );
}

/// The id the steel section gives one family's line, the same rule the bill and
/// the steel list read it by.
String _steelLineId(String element) =>
    'steel_${element.toLowerCase().replaceAll(' ', '_')}';

/// One line's amount from one section of the bill, or null when the section or
/// the line is not there.
///
/// [QuantitySection.parts] is what the total adds up, so a family's total read
/// here is the line the bill printed - not a second measure of the same
/// members.
double? _lineAmount(QuantityBoard? board, String sectionId, String lineId) {
  final QuantitySection? section = board?.sectionById(sectionId);
  if (section == null) return null;
  for (final QuantityLine line in section.parts) {
    if (line.id == lineId) return line.amount;
  }
  return null;
}

/// The concrete the bill holds for one member, m3: the row it keeps under the
/// family's part, or null when it keeps none.
///
/// [rowId] is the bill's own id for the member - `column_C1`, `footing_F1`,
/// `slab_S1` - which is the id its concrete page already prints, so a sheet
/// looking a member up cannot be looking at a different member.
double? concreteOfMember(
  List<ConcreteRow> rows,
  String partId,
  String rowId,
) {
  for (final ConcreteRow row in rows) {
    if (row.partId == partId && row.id == rowId) return row.volumeM3;
  }
  return null;
}

/// A beam line's concrete, m3: the bill keeps one row per span, so a line's
/// figure is the sum of its spans and not one of them.
double? concreteOfBeamLine(List<ConcreteRow> rows, String line) {
  final String prefix = 'beam_${line}_';
  var any = false;
  var sum = 0.0;
  for (final ConcreteRow row in rows) {
    if (row.partId != 'beams' || !row.id.startsWith(prefix)) continue;
    final double? volume = row.volumeM3;
    if (volume == null) continue;
    any = true;
    sum += volume;
  }
  return any ? sum : null;
}

/// Every measured row of one part added up: the figure for a family the sheet
/// prints as a single member, which is the stair.
double? concreteOfPart(List<ConcreteRow> rows, String partId) {
  var any = false;
  var sum = 0.0;
  for (final ConcreteRow row in rows) {
    if (row.partId != partId) continue;
    final double? volume = row.volumeM3;
    if (volume == null) continue;
    any = true;
    sum += volume;
  }
  return any ? sum : null;
}

/// The steel the bill weighs member by member for one family, kg, by the
/// member's own name: the beam mark, the column group, the panel, the pad.
///
/// A family the bill weighs as one line has no entries here, and its sheet
/// prints the word instead of a figure per member.
Map<String, double?> steelByMember(QuantityBoard? board, String element) {
  final Map<String, double?> out = <String, double?>{};
  final QuantitySection? section = board?.sectionById('steel');
  if (section == null) return out;
  final String parent = _steelLineId(element);
  for (final QuantityLine line in section.details) {
    if (line.parentId != parent) continue;
    final String? member = line.member;
    final double? kg = line.amount;
    if (member == null || kg == null) continue;
    out[member] = (out[member] ?? 0.0) + kg;
  }
  return out;
}

/// The same figures added up, for a family the bill weighs as one line.
double? steelOfFamily(Map<String, double?> byMember) {
  if (byMember.isEmpty) return null;
  var any = false;
  var sum = 0.0;
  for (final double? kg in byMember.values) {
    if (kg == null) continue;
    any = true;
    sum += kg;
  }
  return any ? sum : null;
}
