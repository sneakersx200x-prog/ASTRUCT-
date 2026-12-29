// The durability cover of tables (2-21), (2-22) and (2-23): the environment a
// member stands in, and the cover the code asks for it.
//
// This is a different classification from the exposure section of table 4-11.
// Table 4-11 is about the crack width a member may show, and 4-13 raises the
// typed cover for it; tables 2-21 to 2-23 are about the environment the
// concrete has to survive - carbonation, chlorides, sea water - and they print
// a cover, a minimum grade, a water/cement ratio and a cement content for each
// condition. A member answers to both, and the cover that governs is the
// greatest of the fire cover, this table's cover and table 4-13's.
//
// Every row below is transcribed from the scan with its page and its clause.
// The source is docs/references/durability-cover.tsv: fourteen columns read at
// 1200 dpi, one row per condition, with the clause that governs each table
// printed on p.2-31 (carbonation, chlorides) and p.2-33 (sea water).
//
// The table prints one cover per condition, not one per element: the element
// split - slabs, beams and columns, footings - is table 4-13's, and it is
// applied there. A cover that is not in this table is not invented here.
import '../project/project.dart';

/// The three environments the tables are printed for.
enum DurabilityExposure {
  /// جدول (٢-٢١): الكربنة.
  carbonation('2-21', 'الكربنة', '2-4-4-3-2-10', '2-31'),

  /// جدول (٢-٢٢): الكلوريدات.
  chlorides('2-22', 'الكلوريدات', '2-4-4-3-2-11', '2-31'),

  /// جدول (٢-٢٣): ماء البحر.
  seawater('2-23', 'ماء البحر', '2-4-4-3-2-12', '2-33');

  const DurabilityExposure(this.table, this.titleAr, this.clause, this.page);

  /// The table as the print numbers it, `2-21`.
  final String table;

  final String titleAr;

  /// The clause that governs the table, as the print numbers it.
  final String clause;

  /// The printed page the clause is on.
  final String page;
}

/// One row of the three tables: a condition, and what it asks for.
class DurabilityCondition {
  const DurabilityCondition({
    required this.id,
    required this.exposure,
    required this.conditionAr,
    required this.coverReinforcedMm,
    required this.coverPrestressedMm,
    required this.minStrengthNmm2,
  });

  /// The key the project stores, and the name this enum-like row is read by.
  final String id;

  final DurabilityExposure exposure;

  /// The condition as the table prints it.
  final String conditionAr;

  /// The cover for reinforced concrete, mm.
  final double coverReinforcedMm;

  /// The cover for prestressed concrete, mm: the print puts it in brackets.
  final double coverPrestressedMm;

  /// The least characteristic strength the row allows, N/mm2.
  final double minStrengthNmm2;

  String get table => exposure.table;
  String get clause => exposure.clause;
  String get page => exposure.page;

  double coverMm({required bool prestressed}) =>
      prestressed ? coverPrestressedMm : coverReinforcedMm;

  /// `جدول (٢-٢١) · الكربنة` - the row named the way the reader looks it up.
  String get label => 'جدول (${exposure.table}) · $conditionAr';
}

/// The twelve conditions of tables 2-21 to 2-23, in the print's order.
const List<DurabilityCondition> kDurabilityConditions = <DurabilityCondition>[
  DurabilityCondition(
    id: 'carbonation_severe_dry',
    exposure: DurabilityExposure.carbonation,
    conditionAr: 'بيئة شديدة الجفاف (رطوبة نسبية أقل من ٣٠٪)',
    coverReinforcedMm: 20,
    coverPrestressedMm: 20,
    minStrengthNmm2: 20,
  ),
  DurabilityCondition(
    id: 'carbonation_dry_or_permanently_wet',
    exposure: DurabilityExposure.carbonation,
    conditionAr: 'جفاف (رطوبة نسبية ٣٠: ٥٠٪) أو بلل دائم',
    coverReinforcedMm: 25,
    coverPrestressedMm: 25,
    minStrengthNmm2: 25,
  ),
  DurabilityCondition(
    id: 'carbonation_near_continuous_wet',
    exposure: DurabilityExposure.carbonation,
    conditionAr: 'بلل شبه مستمر ونادر الجفاف',
    coverReinforcedMm: 35,
    coverPrestressedMm: 45,
    minStrengthNmm2: 30,
  ),
  DurabilityCondition(
    id: 'carbonation_moderate_humidity',
    exposure: DurabilityExposure.carbonation,
    conditionAr: 'رطوبة معتدلة (رطوبة نسبية ٥٠: ٧٠٪)',
    coverReinforcedMm: 35,
    coverPrestressedMm: 45,
    minStrengthNmm2: 30,
  ),
  DurabilityCondition(
    id: 'carbonation_wet_dry_cycles',
    exposure: DurabilityExposure.carbonation,
    conditionAr: 'دورات من البلل والجفاف',
    coverReinforcedMm: 40,
    coverPrestressedMm: 50,
    minStrengthNmm2: 35,
  ),
  DurabilityCondition(
    id: 'chlorides_moderate_humidity',
    exposure: DurabilityExposure.chlorides,
    conditionAr: 'أجواء ذات رطوبة معتدلة ومحملة الكلوريدات',
    coverReinforcedMm: 45,
    coverPrestressedMm: 55,
    minStrengthNmm2: 30,
  ),
  DurabilityCondition(
    id: 'chlorides_pools_industrial_waste',
    exposure: DurabilityExposure.chlorides,
    conditionAr: 'منشآت أحواض السباحة وعناصر معرضة لمخلفات صناعية تحتوي '
        'أملاح كلوريدات',
    coverReinforcedMm: 50,
    coverPrestressedMm: 60,
    minStrengthNmm2: 35,
  ),
  DurabilityCondition(
    id: 'chlorides_wet_dry_cycles',
    exposure: DurabilityExposure.chlorides,
    conditionAr: 'دورات بلل وجفاف مع وجود أملاح كلوريدات (كباري، رصف طرق، '
        'ممرات طائرات، مواقف سيارات)',
    coverReinforcedMm: 60,
    coverPrestressedMm: 70,
    minStrengthNmm2: 40,
  ),
  DurabilityCondition(
    id: 'seawater_salt_laden_air',
    exposure: DurabilityExposure.seawater,
    conditionAr: 'أجواء محملة بالأملاح',
    coverReinforcedMm: 45,
    coverPrestressedMm: 55,
    minStrengthNmm2: 35,
  ),
  DurabilityCondition(
    id: 'seawater_continuous_immersion_precast',
    exposure: DurabilityExposure.seawater,
    conditionAr: 'غمر مستمر بماء البحر - خرسانة سابقة الصب',
    coverReinforcedMm: 50,
    coverPrestressedMm: 60,
    minStrengthNmm2: 40,
  ),
  DurabilityCondition(
    id: 'seawater_continuous_immersion_in_situ',
    exposure: DurabilityExposure.seawater,
    conditionAr: 'غمر مستمر بماء البحر - الصب في الموقع',
    coverReinforcedMm: 50,
    coverPrestressedMm: 60,
    minStrengthNmm2: 40,
  ),
  DurabilityCondition(
    id: 'seawater_tidal_and_splash',
    exposure: DurabilityExposure.seawater,
    conditionAr: 'مناطق المد والجزر والمناطق المعرضة لتلاطم الأمواج',
    coverReinforcedMm: 60,
    coverPrestressedMm: 70,
    minStrengthNmm2: 45,
  ),
];

/// The key the project stores the condition under, beside the other cover keys.
const String kDurabilityConditionKey = 'durabilityCondition';

/// The condition with this id, or null when the project has not chosen one.
DurabilityCondition? durabilityConditionById(String? id) {
  if (id == null || id.isEmpty) return null;
  for (final DurabilityCondition c in kDurabilityConditions) {
    if (c.id == id) return c;
  }
  return null;
}

/// The project's own condition, or null when nobody has chosen one.
///
/// It is one choice for the building: the environment is the site and the use,
/// not the member. The member's own share of the cover is table 4-13's, and the
/// fire cover is the fire table's; this one answers the third question.
DurabilityCondition? projectDurabilityCondition(Project? p) =>
    durabilityConditionById(p?.value<String>('cover', kDurabilityConditionKey));
