// جدول (٤-١٣) ص.٤-٧٢ «الحد الأدنى لسمك الغطاء الخرساني», in one place.
//
// The table is the chapter-4 cover rule, and it is read off the chapter-4
// exposure axis: [ExposureSection], the four sections of جدول (٤-١١) p.4-68
// whose limits جدول (٤-١٢) p.4-69 gives. It is NOT the chapter-2 cover class
// (`ExposureClass`: carbonation, chlorides, sea water, sulphates, tables
// 2-21…2-24), and the two cannot be one type: one sorts a member by what
// attacks it, the other by how exposed its tension face is. The chapter-4
// rules take the section and nothing else; `test/engine/exposure_axis_test.dart`
// holds that line.
//
// The page was read at 600 dpi, both header bands and all four rows, printed
// p.4-72 (PDF 152):
//
//   column «قسم تعرض سطح الشد»      الأول  الثاني  الثالث  الرابع
//   عام لجميع العناصر عدا الحوائط
//   والبلاطات المصمتة   f_cu ≤ 25     25     30      35      45
//                       f_cu > 25     20     25      30      40
//   للحوائط والبلاطات المصمتة
//                       f_cu ≤ 25     20     25      30      40
//                       f_cu > 25     20     20      25      35
//
// and the table's own footnote binds both columns: «يجب ألا يقل سمك الغطاء
// الخرساني بأي حال عن قطر أكبر سيخ مستعمل في التسليح» — the cover is never
// less than the largest bar. That is why the requirement is the greater of the
// table's cell and the bar, and not the cell alone.

import 'dart:math' as math;

import '../tools/crack_width.dart' show ExposureSection;

/// Which pair of columns of جدول (٤-١٣) a member reads.
///
/// The two pairs are not interchangeable: the general column is five
/// millimetres more than the walls column in seven of the eight cells, so a
/// beam read off the walls pair would be under-covered, and a wall read off the
/// general pair would be over-covered by five.
enum CoverColumn {
  /// «عام لجميع العناصر عدا الحوائط والبلاطات المصمتة» — beams, columns,
  /// footings, and every member that is not a wall or a solid slab.
  general,

  /// «للحوائط والبلاطات المصمتة».
  wallsAndSolidSlabs,
}

/// Which requirement set the cover. The four are floors that apply together,
/// so the member is built at the greatest of them and the row has to say which
/// one that was: a cover of 30 that came from the fire clause is a different
/// fact from a cover of 30 typed by the engineer.
enum CoverGoverns { typed, table, bar, fire, durability }

/// What جدول (٤-١٣) asks of one member: the table's cell, the bar, and the
/// greater of the two.
class CoverRequirement {
  const CoverRequirement({
    required this.tableMm,
    required this.barMm,
    required this.requiredMm,
    required this.section,
    required this.column,
  });

  final double tableMm;
  final double barMm;

  /// The cover the member has to be built with: max(table, largest bar).
  final double requiredMm;

  /// The section the cell was read for. It is part of the value, not a note:
  /// a requirement that cannot say which section it came from is a number the
  /// reader has to trust.
  final ExposureSection section;

  final CoverColumn column;

  /// The bar diameter the cover was raised to, when the bar and not the table
  /// governs.
  double? get raisedToBarMm => barMm > tableMm ? barMm : null;

  /// True where the bar diameter, not the table, sets the cover.
  bool get barGoverns => barMm > tableMm;

  static const String clause = 'جدول 4-13';
  static const String page = 'p.4-72';
}

/// The cell of جدول (٤-١٣) for [section], raised to [largestBarMm].
///
/// [fcu] picks the pair of columns inside the section's row: the table prints
/// one pair for concrete at or below 25 N/mm² and one above it, and the weaker
/// concrete takes the larger cover. A grade of zero is not a grade: it is read
/// as the at-or-below-25 column, which is the larger of the two, and the design
/// that calls this has already refused for the missing grade.
CoverRequirement coverFromTable({
  required ExposureSection section,
  required CoverColumn column,
  required double fcu,
  required double largestBarMm,
}) {
  const generalBelow25 = <double>[25, 30, 35, 45];
  const generalAbove25 = <double>[20, 25, 30, 40];
  const wallsBelow25 = <double>[20, 25, 30, 40];
  const wallsAbove25 = <double>[20, 20, 25, 35];
  final above = fcu > 25;
  final cells = switch (column) {
    CoverColumn.general => above ? generalAbove25 : generalBelow25,
    CoverColumn.wallsAndSolidSlabs => above ? wallsAbove25 : wallsBelow25,
  };
  final table = cells[section.number - 1];
  final bar = largestBarMm > 0 ? largestBarMm : 0.0;
  return CoverRequirement(
    tableMm: table,
    barMm: bar,
    requiredMm: math.max(table, bar),
    section: section,
    column: column,
  );
}

/// The cover a member is designed with: what the engineer typed, raised to
/// جدول (٤-١٣) for the project's section and to the largest bar in it.
///
/// [section] null is a project that has not chosen one. Then the typed value
/// stands alone and [table] is null, so the row that prints this cover can say
/// the section is not chosen instead of presenting a chapter-4 number that was
/// never read. Nothing here fills a section in.
class DesignCover {
  const DesignCover({
    required this.mm,
    required this.typedMm,
    required this.table,
    this.fireMm = 0,
    this.durabilityMm = 0,
    this.governs = CoverGoverns.typed,
  });

  /// The cover the section is measured with.
  final double mm;

  /// What the engineer typed, before the table and the bar were applied.
  final double typedMm;

  /// The fire clause's cover for this member at the project's fire period, mm.
  /// Zero where no fire row applies (a buried footing) or where the row is not
  /// transcribed.
  ///
  /// The fire requirement is a cover requirement, not a second check on top of
  /// the design: a member designed at 20 mm with a fire check beside it that
  /// says 25 is a member designed short, and the check is doing the designing.
  final double fireMm;

  /// The chapter-2 environment table's cover for the project's condition, mm:
  /// tables (2-21) to (2-23). Zero where the project has chosen no condition,
  /// and zero is not a requirement - it is the absence of one.
  final double durabilityMm;

  /// Which of the five set [mm].
  final CoverGoverns governs;

  /// The table's requirement, or null when the project holds no section.
  final CoverRequirement? table;

  /// True where the table, not the typed value, sets [mm].
  bool get fromTable => table != null && table!.requiredMm > typedMm;

  /// True where the largest bar, not the table's cell, sets [mm].
  bool get fromBar => fromTable && table!.barGoverns;

  /// True where the project has no exposure section, so no chapter-4 cover
  /// could be read.
  bool get sectionMissing => table == null;

  /// The section the cover was read for, when there is one.
  ExposureSection? get section => table?.section;
}

/// [DesignCover] for one member: the typed cover, the project's section, and
/// the member's own largest bar.
DesignCover? designCoverOrNull({
  required double typedMm,
  required ExposureSection? section,
  required CoverColumn column,
  required double fcu,
  required double largestBarMm,
  double fireMm = 0,
  double durabilityMm = 0,
}) {
  // No section: the table cannot be entered, and the cover is not the app's to
  // choose. The typed number is not an answer - it is a cover the table allows
  // for section 1 at f_cu > 25 and for nothing else, so a section-3 building
  // was designed 5 mm shallow and a section-4 one 15 mm, with nothing said.
  if (section == null) return null;
  final requirement = coverFromTable(
    section: section,
    column: column,
    fcu: fcu,
    largestBarMm: largestBarMm,
  );
  final fire = fireMm > 0 ? fireMm : 0.0;
  final durability = durabilityMm > 0 ? durabilityMm : 0.0;
  final mm = math.max(
    math.max(typedMm, requirement.requiredMm),
    math.max(fire, durability),
  );
  // Ties go to the clause that is a requirement rather than to the number that
  // was typed: at 30/30 the row says the fire clause, because that is the one
  // a reader has to be able to find in the code.
  final governs = mm == fire
      ? CoverGoverns.fire
      : (mm == durability
            ? CoverGoverns.durability
            : (mm == requirement.requiredMm
                  ? (requirement.barGoverns
                        ? CoverGoverns.bar
                        : CoverGoverns.table)
                  : CoverGoverns.typed));
  return DesignCover(
    mm: mm,
    typedMm: typedMm,
    table: requirement,
    fireMm: fire,
    durabilityMm: durability,
    governs: governs,
  );
}

/// The cover, with the typed number standing in when the project states no
/// exposure section.
///
/// LEGACY, and it keeps the defect [designCoverOrNull] was written to remove: a
/// member designed at the number the card held, with no table behind it. Two
/// call sites still read it - `beam_loads.dart` and `pile_cap_from_model.dart` -
/// and each needs its own refusal text and its own page before it moves. Every
/// other caller is on [designCoverOrNull].
/// The cover a member is designed with, or null when the project states no
/// exposure section.
///
/// This used to answer a number when the section was absent - `max(typed,
/// fire, durability)` with `table: null` - and that fallback was the whole
/// defect: "the section is not chosen" turned into a number that entered the
/// depth, the steel and the drawing, and nothing on any screen said a table had
/// not been read. Absent is absent: the member refuses and names the section,
/// exactly as it refuses a missing grade.
///
/// The callers are the four places a member is assembled (columns, beams, pile
/// caps and the two-way slab), and every one of them has a refusal to hand back.
DesignCover? designCover({
  required double typedMm,
  required ExposureSection? section,
  required CoverColumn column,
  required double fcu,
  required double largestBarMm,
  double fireMm = 0,
  double durabilityMm = 0,
}) {
  return designCoverOrNull(
    typedMm: typedMm,
    section: section,
    column: column,
    fcu: fcu,
    largestBarMm: largestBarMm,
    fireMm: fireMm,
    durabilityMm: durabilityMm,
  );
}
