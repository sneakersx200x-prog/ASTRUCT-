// The cover tables, as the printed pages state them.
//
// Transcribed from `docs/references/durability-cover.tsv` and
// `docs/references/cover-tables.tsv`, which carry the page, the table number and
// the clause each cell was read from. `test/engine/cover_tables_test.dart` parses
// the same two files and compares them with these rows, so a cell that drifts
// from the reference fails a test instead of printing a wrong cover.
//
// Nothing here computes: the tables print a number per (class, condition) and
// per (member, condition, hours), and this file holds exactly those numbers.
// The reading of a dash is the caller's, and it is a refusal - see
// `cover_tables.dart`.

/// One durability cell: Tables 2-21 to 2-23, a row per exposure class and
/// condition. The printed tables carry no member column: the cover is the same
/// for a slab, a beam and a column at the same class and condition, and this
/// list does not invent a member split the page does not have.
class DurabilityCell {
  const DurabilityCell({
    required this.exposure,
    required this.conditionId,
    required this.conditionAr,
    required this.reinforcedMm,
    required this.prestressedMm,
    required this.table,
    required this.clause,
    required this.printedPage,
  });

  final String exposure;
  final String conditionId;
  final String conditionAr;
  final double reinforcedMm;
  final double prestressedMm;
  final String table;
  final String clause;
  final String printedPage;
}

/// One fire cell: Tables 2-25 (slab), 2-26 (beam), 2-28 (column). A null
/// [mm] is the printed dash, which is a refusal and not a missing number.
class FireCell {
  const FireCell({
    required this.member,
    required this.condition,
    required this.hours,
    required this.mm,
    required this.table,
    required this.printedPage,
  });

  final String member;
  final String condition;
  final double hours;
  final double? mm;
  final String table;
  final String printedPage;
}

const List<DurabilityCell> kDurabilityCells = <DurabilityCell>[
  DurabilityCell(exposure: 'carbonation', conditionId: 'carbonation_severe_dry', conditionAr: 'بيئة شديدة الجفاف (رطوبة نسبية أقل من ٣٠٪)', reinforcedMm: 20, prestressedMm: 20, table: '2-21', clause: '؟', printedPage: '2-32'),
  DurabilityCell(exposure: 'carbonation', conditionId: 'carbonation_dry_or_permanently_wet', conditionAr: 'جفاف (رطوبة نسبية ٣٠: ٥٠٪) أو بلل دائم', reinforcedMm: 25, prestressedMm: 25, table: '2-21', clause: '؟', printedPage: '2-32'),
  DurabilityCell(exposure: 'carbonation', conditionId: 'carbonation_near_continuous_wet', conditionAr: 'بلل شبه مستمر ونادر الجفاف', reinforcedMm: 35, prestressedMm: 45, table: '2-21', clause: '؟', printedPage: '2-32'),
  DurabilityCell(exposure: 'carbonation', conditionId: 'carbonation_moderate_humidity', conditionAr: 'رطوبة معتدلة (رطوبة نسبية ٥٠: ٧٠٪)', reinforcedMm: 35, prestressedMm: 45, table: '2-21', clause: '؟', printedPage: '2-32'),
  DurabilityCell(exposure: 'carbonation', conditionId: 'carbonation_wet_dry_cycles', conditionAr: 'دورات من البلل والجفاف', reinforcedMm: 40, prestressedMm: 50, table: '2-21', clause: '؟', printedPage: '2-32'),
  DurabilityCell(exposure: 'chlorides', conditionId: 'chlorides_moderate_humidity', conditionAr: 'أجواء ذات رطوبة معتدلة ومحملة الكلوريدات', reinforcedMm: 45, prestressedMm: 55, table: '2-22', clause: '؟', printedPage: '2-33'),
  DurabilityCell(exposure: 'chlorides', conditionId: 'chlorides_pools_industrial_waste', conditionAr: 'منشآت أحواض السباحة وعناصر معرضة لمخلفات صناعية تحتوي أملاح كلوريدات', reinforcedMm: 50, prestressedMm: 60, table: '2-22', clause: '؟', printedPage: '2-33'),
  DurabilityCell(exposure: 'chlorides', conditionId: 'chlorides_wet_dry_cycles', conditionAr: 'دورات بلل وجفاف مع وجود أملاح كلوريدات (كباري، رصف طرق، ممرات طائرات، مواقف سيارات)', reinforcedMm: 60, prestressedMm: 70, table: '2-22', clause: '؟', printedPage: '2-33'),
  DurabilityCell(exposure: 'seawater', conditionId: 'seawater_salt_laden_air', conditionAr: 'أجواء محملة بالأملاح', reinforcedMm: 45, prestressedMm: 55, table: '2-23', clause: '٢-٤-٤-٣-٢-١٢ (مطبوع)', printedPage: '2-34'),
  DurabilityCell(exposure: 'seawater', conditionId: 'seawater_continuous_immersion_precast', conditionAr: 'غمر مستمر بماء البحر - خرسانة سابقة الصب', reinforcedMm: 50, prestressedMm: 60, table: '2-23', clause: '٢-٤-٤-٣-٢-١٢ (مطبوع)', printedPage: '2-34'),
  DurabilityCell(exposure: 'seawater', conditionId: 'seawater_continuous_immersion_in_situ', conditionAr: 'غمر مستمر بماء البحر - الصب في الموقع', reinforcedMm: 50, prestressedMm: 60, table: '2-23', clause: '٢-٤-٤-٣-٢-١٢ (مطبوع)', printedPage: '2-34'),
  DurabilityCell(exposure: 'seawater', conditionId: 'seawater_tidal_and_splash', conditionAr: 'مناطق المد والجزر والمناطق المعرضة لتلاطم الأمواج', reinforcedMm: 60, prestressedMm: 70, table: '2-23', clause: '٢-٤-٤-٣-٢-١٢ (مطبوع)', printedPage: '2-34'),
];

const List<FireCell> kFireCells = <FireCell>[
  FireCell(member: 'slab', condition: 'ركام سيليسي - خرسانة مسلحة', hours: 1, mm: 20, table: '2-25', printedPage: '2-39'),
  FireCell(member: 'slab', condition: 'ركام سيليسي - خرسانة مسلحة', hours: 1.5, mm: 25, table: '2-25', printedPage: '2-39'),
  FireCell(member: 'slab', condition: 'ركام سيليسي - خرسانة مسلحة', hours: 2, mm: 30, table: '2-25', printedPage: '2-39'),
  FireCell(member: 'slab', condition: 'ركام سيليسي - خرسانة مسلحة', hours: 3, mm: 40, table: '2-25', printedPage: '2-39'),
  FireCell(member: 'slab', condition: 'ركام سيليسي - خرسانة مسلحة', hours: 4, mm: 50, table: '2-25', printedPage: '2-39'),
  FireCell(member: 'slab', condition: 'ركام كربوناتي أو متوسط الوزن - خرسانة مسلحة', hours: 1, mm: 20, table: '2-25', printedPage: '2-39'),
  FireCell(member: 'slab', condition: 'ركام كربوناتي أو متوسط الوزن - خرسانة مسلحة', hours: 1.5, mm: 20, table: '2-25', printedPage: '2-39'),
  FireCell(member: 'slab', condition: 'ركام كربوناتي أو متوسط الوزن - خرسانة مسلحة', hours: 2, mm: 25, table: '2-25', printedPage: '2-39'),
  FireCell(member: 'slab', condition: 'ركام كربوناتي أو متوسط الوزن - خرسانة مسلحة', hours: 3, mm: 30, table: '2-25', printedPage: '2-39'),
  FireCell(member: 'slab', condition: 'ركام كربوناتي أو متوسط الوزن - خرسانة مسلحة', hours: 4, mm: 40, table: '2-25', printedPage: '2-39'),
  FireCell(member: 'slab', condition: 'ركام سيليسي - خرسانة سابقة الإجهاد', hours: 1, mm: 30, table: '2-25', printedPage: '2-39'),
  FireCell(member: 'slab', condition: 'ركام سيليسي - خرسانة سابقة الإجهاد', hours: 1.5, mm: 40, table: '2-25', printedPage: '2-39'),
  FireCell(member: 'slab', condition: 'ركام سيليسي - خرسانة سابقة الإجهاد', hours: 2, mm: 45, table: '2-25', printedPage: '2-39'),
  FireCell(member: 'slab', condition: 'ركام سيليسي - خرسانة سابقة الإجهاد', hours: 3, mm: 60, table: '2-25', printedPage: '2-39'),
  FireCell(member: 'slab', condition: 'ركام سيليسي - خرسانة سابقة الإجهاد', hours: 4, mm: 75, table: '2-25', printedPage: '2-39'),
  FireCell(member: 'slab', condition: 'ركام كربوناتي أو متوسط الوزن - خرسانة سابقة الإجهاد', hours: 1, mm: 25, table: '2-25', printedPage: '2-39'),
  FireCell(member: 'slab', condition: 'ركام كربوناتي أو متوسط الوزن - خرسانة سابقة الإجهاد', hours: 1.5, mm: 35, table: '2-25', printedPage: '2-39'),
  FireCell(member: 'slab', condition: 'ركام كربوناتي أو متوسط الوزن - خرسانة سابقة الإجهاد', hours: 2, mm: 40, table: '2-25', printedPage: '2-39'),
  FireCell(member: 'slab', condition: 'ركام كربوناتي أو متوسط الوزن - خرسانة سابقة الإجهاد', hours: 3, mm: 50, table: '2-25', printedPage: '2-39'),
  FireCell(member: 'slab', condition: 'ركام كربوناتي أو متوسط الوزن - خرسانة سابقة الإجهاد', hours: 4, mm: 65, table: '2-25', printedPage: '2-39'),
  FireCell(member: 'beam', condition: 'كمرات مستمرة - كل الأنواع - ١٠×س≤٢,٦', hours: 1, mm: 40, table: '2-26', printedPage: '2-40'),
  FireCell(member: 'beam', condition: 'كمرات مستمرة - كل الأنواع - ١٠×س≤٢,٦', hours: 1.5, mm: 40, table: '2-26', printedPage: '2-40'),
  FireCell(member: 'beam', condition: 'كمرات مستمرة - كل الأنواع - ١٠×س≤٢,٦', hours: 2, mm: 40, table: '2-26', printedPage: '2-40'),
  FireCell(member: 'beam', condition: 'كمرات مستمرة - كل الأنواع - ١٠×س≤٢,٦', hours: 3, mm: 65, table: '2-26', printedPage: '2-40'),
  FireCell(member: 'beam', condition: 'كمرات مستمرة - كل الأنواع - ١٠×س≤٢,٦', hours: 4, mm: null, table: '2-26', printedPage: '2-40'),
  FireCell(member: 'beam', condition: 'كمرات مستمرة - كربوناتي أو سيليسي - ٢٠×س≤١,٠', hours: 1, mm: 40, table: '2-26', printedPage: '2-40'),
  FireCell(member: 'beam', condition: 'كمرات مستمرة - كربوناتي أو سيليسي - ٢٠×س≤١,٠', hours: 1.5, mm: 40, table: '2-26', printedPage: '2-40'),
  FireCell(member: 'beam', condition: 'كمرات مستمرة - كربوناتي أو سيليسي - ٢٠×س≤١,٠', hours: 2, mm: 40, table: '2-26', printedPage: '2-40'),
  FireCell(member: 'beam', condition: 'كمرات مستمرة - كربوناتي أو سيليسي - ٢٠×س≤١,٠', hours: 3, mm: 55, table: '2-26', printedPage: '2-40'),
  FireCell(member: 'beam', condition: 'كمرات مستمرة - كربوناتي أو سيليسي - ٢٠×س≤١,٠', hours: 4, mm: 70, table: '2-26', printedPage: '2-40'),
  FireCell(member: 'beam', condition: 'كمرات مستمرة - كربوناتي أو سيليسي - ٢٠≤س', hours: 1, mm: 40, table: '2-26', printedPage: '2-40'),
  FireCell(member: 'beam', condition: 'كمرات مستمرة - كربوناتي أو سيليسي - ٢٠≤س', hours: 1.5, mm: 40, table: '2-26', printedPage: '2-40'),
  FireCell(member: 'beam', condition: 'كمرات مستمرة - كربوناتي أو سيليسي - ٢٠≤س', hours: 2, mm: 40, table: '2-26', printedPage: '2-40'),
  FireCell(member: 'beam', condition: 'كمرات مستمرة - كربوناتي أو سيليسي - ٢٠≤س', hours: 3, mm: 45, table: '2-26', printedPage: '2-40'),
  FireCell(member: 'beam', condition: 'كمرات مستمرة - كربوناتي أو سيليسي - ٢٠≤س', hours: 4, mm: 60, table: '2-26', printedPage: '2-40'),
  FireCell(member: 'beam', condition: 'كمرات مستمرة - متوسط الوزن - ١٠×س≤١,٠', hours: 1, mm: 40, table: '2-26', printedPage: '2-40'),
  FireCell(member: 'beam', condition: 'كمرات مستمرة - متوسط الوزن - ١٠×س≤١,٠', hours: 1.5, mm: 40, table: '2-26', printedPage: '2-40'),
  FireCell(member: 'beam', condition: 'كمرات مستمرة - متوسط الوزن - ١٠×س≤١,٠', hours: 2, mm: 40, table: '2-26', printedPage: '2-40'),
  FireCell(member: 'beam', condition: 'كمرات مستمرة - متوسط الوزن - ١٠×س≤١,٠', hours: 3, mm: 45, table: '2-26', printedPage: '2-40'),
  FireCell(member: 'beam', condition: 'كمرات مستمرة - متوسط الوزن - ١٠×س≤١,٠', hours: 4, mm: 60, table: '2-26', printedPage: '2-40'),
  FireCell(member: 'beam', condition: 'كمرات بسيطة الارتكاز - كل الأنواع - ١٠×س≤٢,٦', hours: 1, mm: 40, table: '2-26', printedPage: '2-40'),
  FireCell(member: 'beam', condition: 'كمرات بسيطة الارتكاز - كل الأنواع - ١٠×س≤٢,٦', hours: 1.5, mm: 45, table: '2-26', printedPage: '2-40'),
  FireCell(member: 'beam', condition: 'كمرات بسيطة الارتكاز - كل الأنواع - ١٠×س≤٢,٦', hours: 2, mm: 65, table: '2-26', printedPage: '2-40'),
  FireCell(member: 'beam', condition: 'كمرات بسيطة الارتكاز - كل الأنواع - ١٠×س≤٢,٦', hours: 3, mm: null, table: '2-26', printedPage: '2-40'),
  FireCell(member: 'beam', condition: 'كمرات بسيطة الارتكاز - كل الأنواع - ١٠×س≤٢,٦', hours: 4, mm: null, table: '2-26', printedPage: '2-40'),
  FireCell(member: 'beam', condition: 'كمرات بسيطة الارتكاز - كربوناتي أو سيليسي - ٢٠×س≤١,٠', hours: 1, mm: 40, table: '2-26', printedPage: '2-40'),
  FireCell(member: 'beam', condition: 'كمرات بسيطة الارتكاز - كربوناتي أو سيليسي - ٢٠×س≤١,٠', hours: 1.5, mm: 45, table: '2-26', printedPage: '2-40'),
  FireCell(member: 'beam', condition: 'كمرات بسيطة الارتكاز - كربوناتي أو سيليسي - ٢٠×س≤١,٠', hours: 2, mm: 65, table: '2-26', printedPage: '2-40'),
  FireCell(member: 'beam', condition: 'كمرات بسيطة الارتكاز - كربوناتي أو سيليسي - ٢٠×س≤١,٠', hours: 3, mm: null, table: '2-26', printedPage: '2-40'),
  FireCell(member: 'beam', condition: 'كمرات بسيطة الارتكاز - كربوناتي أو سيليسي - ٢٠×س≤١,٠', hours: 4, mm: null, table: '2-26', printedPage: '2-40'),
  FireCell(member: 'beam', condition: 'كمرات بسيطة الارتكاز - كربوناتي أو سيليسي - ٢٠≤س', hours: 1, mm: 40, table: '2-26', printedPage: '2-40'),
  FireCell(member: 'beam', condition: 'كمرات بسيطة الارتكاز - كربوناتي أو سيليسي - ٢٠≤س', hours: 1.5, mm: 45, table: '2-26', printedPage: '2-40'),
  FireCell(member: 'beam', condition: 'كمرات بسيطة الارتكاز - كربوناتي أو سيليسي - ٢٠≤س', hours: 2, mm: 55, table: '2-26', printedPage: '2-40'),
  FireCell(member: 'beam', condition: 'كمرات بسيطة الارتكاز - كربوناتي أو سيليسي - ٢٠≤س', hours: 3, mm: 65, table: '2-26', printedPage: '2-40'),
  FireCell(member: 'beam', condition: 'كمرات بسيطة الارتكاز - كربوناتي أو سيليسي - ٢٠≤س', hours: 4, mm: 75, table: '2-26', printedPage: '2-40'),
  FireCell(member: 'beam', condition: 'كمرات بسيطة الارتكاز - متوسط الوزن - ١٠×س≤١,٠', hours: 1, mm: 40, table: '2-26', printedPage: '2-40'),
  FireCell(member: 'beam', condition: 'كمرات بسيطة الارتكاز - متوسط الوزن - ١٠×س≤١,٠', hours: 1.5, mm: 45, table: '2-26', printedPage: '2-40'),
  FireCell(member: 'beam', condition: 'كمرات بسيطة الارتكاز - متوسط الوزن - ١٠×س≤١,٠', hours: 2, mm: 55, table: '2-26', printedPage: '2-40'),
  FireCell(member: 'beam', condition: 'كمرات بسيطة الارتكاز - متوسط الوزن - ١٠×س≤١,٠', hours: 3, mm: 65, table: '2-26', printedPage: '2-40'),
  FireCell(member: 'beam', condition: 'كمرات بسيطة الارتكاز - متوسط الوزن - ١٠×س≤١,٠', hours: 4, mm: 75, table: '2-26', printedPage: '2-40'),
  FireCell(member: 'column', condition: 'كل أنواع الركام', hours: 0.5, mm: 20, table: '2-28', printedPage: '2-41'),
  FireCell(member: 'column', condition: 'كل أنواع الركام', hours: 1, mm: 25, table: '2-28', printedPage: '2-41'),
  FireCell(member: 'column', condition: 'كل أنواع الركام', hours: 1.5, mm: 35, table: '2-28', printedPage: '2-41'),
  FireCell(member: 'column', condition: 'كل أنواع الركام', hours: 2, mm: 40, table: '2-28', printedPage: '2-41'),
  FireCell(member: 'column', condition: 'كل أنواع الركام', hours: 3, mm: 45, table: '2-28', printedPage: '2-41'),
  FireCell(member: 'column', condition: 'كل أنواع الركام', hours: 4, mm: 50, table: '2-28', printedPage: '2-41'),
];
