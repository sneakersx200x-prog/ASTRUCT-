// The cover that governs a member: fire, corrosion, and the bar.
//
// This is the chapter-2 cover path - جدول ٢-٢١'s conditions, the fire tables,
// and the rule that a cover is the greatest of them, never their sum. It lived
// in the aggregate engine, where it read the chapter-2 exposure class beside
// the chapter-4 section and the two looked like one classification. They are
// not: the chapter-2 class sorts a member by what attacks it and prints cover
// ranges; the chapter-4 section sorts its tension face and prints w_kmax. The
// chapter-4 rules read `cover_table.dart`; this file reads the chapter-2 side,
// and `test/engine/exposure_axis_test.dart` holds the line between them.

// ---------------------------------------------------------------------------
// The exposure condition and the cover it asks for.
//
// The condition is a row of جدول 2-21: what the element is exposed to, in words.
// The cover each row prints lives here once, so that a correction is one number
// in one place and not a hunt through screens.
// ---------------------------------------------------------------------------

/// Cover for a dry interior, جدول 2-21.
const double kDryCoverMm = 25;

/// Cover for moderate humidity, ٥٠–٧٠٪, جدول 2-21: 35 mm, read off p.2-32
/// at 600 dpi. This is the row a residential building lands on. The (٤٠) in
/// the table is for prestressed work only, not an alternative.
const double kModerateHumidityCoverMm = 35;

/// One row of جدول 2-21: the condition in words, and the cover it asks for.
class ExposureCondition {
  const ExposureCondition({
    required this.id,
    required this.labelAr,
    required this.coverMm,
    required this.descriptionAr,
  });

  final String id;
  final String labelAr;
  final double coverMm;

  /// The row's own description, so the user picks by what the element is, not
  /// by a number they would have to already know.
  final String descriptionAr;

  static const dry = ExposureCondition(
    id: 'dry',
    labelAr: 'جفاف ٢٠–٥٠٪',
    coverMm: kDryCoverMm,
    descriptionAr: 'عناصر خرسانية داخلية في جو جاف، رطوبة نسبية ٢٠–٥٠٪',
  );

  static const moderateHumidity = ExposureCondition(
    id: 'moderate',
    labelAr: 'رطوبة معتدلة ٥٠–٧٠٪',
    coverMm: kModerateHumidityCoverMm,
    descriptionAr: 'عناصر خرسانية داخل المبنى معرضة لرطوبة معتدلة أو مرتفعة، والعناصر الخارجية المحمية من الأمطار',
  );

  /// Only the rows read off the table are here. A row that is not in this list
  /// is not claimed: no condition is invented to fill it.
  static const all = <ExposureCondition>[dry, moderateHumidity];

  static const String table = 'جدول 2-21';

  /// The page is not transcribed yet, so the app says so rather than print a
  /// number it does not have.
  static const String page = 'p.2-32';

  static ExposureCondition? byId(String id) {
    for (final c in all) {
      if (c.id == id) return c;
    }
    return null;
  }
}

/// The condition the screen opens on: moderate humidity, which is what a
/// residential building is. It is a default, not the engineer's choice, and the
/// screen says so until they touch it.
const ExposureCondition kDefaultExposureCondition =
    ExposureCondition.moderateHumidity;

/// True: the ٣٥ and the ٢٥ are read off جدول 2-21 p.2-32 at 600 dpi.
const bool kExposureCoverConfirmed = true;

/// One contributor to the cover: how much it asks for, and what it is.
class CoverContributor {
  const CoverContributor({
    required this.mm,
    required this.what,
    required this.source,
  });

  final double mm;
  final String what;
  final String source;
}

/// The cover that governs: the largest of the contributors, never their sum.
///
/// Three things set a cover and the code takes the greatest of them - fire,
/// corrosion, and an absolute minimum - plus the bar diameter, which no cover
/// may fall below. The aggregate does not enter this: it enters the clear
/// spacing and the weight, not the cover.
class GoverningCover {
  const GoverningCover({
    required this.requiredMm,
    required this.contributors,
    required this.governing,
  });

  final double requiredMm;
  final List<CoverContributor> contributors;

  /// Which contributor set the number.
  final String governing;

  String get line =>
      'الغطاء الحاكم ${requiredMm.toStringAsFixed(0)} مم — من \u2066$governing\u2069. '
      'الباقي: ${contributors.where((c) => c.what != governing).map((c) => '${c.what} ${c.mm.toStringAsFixed(0)}').join(' · ')}';
}

GoverningCover coverGoverns({
  required double fireMm,
  required double durabilityMm,
  required double absoluteMinMm,
  required double largestBarMm,
}) {
  final list = <CoverContributor>[
    if (fireMm > 0)
      CoverContributor(
        mm: fireMm,
        what: 'الحريق',
        source: 'جدول 2-25 / 2-26 / 2-28',
      ),
    if (durabilityMm > 0)
      CoverContributor(
        mm: durabilityMm,
        what: 'الغطاء البيئي',
        source: '\u2066${ExposureCondition.table}\u2069 — وصف التعرض',
      ),
    if (absoluteMinMm > 0)
      CoverContributor(
        mm: absoluteMinMm,
        what: 'التماسك',
        // TODO: clause not identified. جدول ٤-١٣ is a cover by exposure class;
        // it has no bond row and no f_cu decision column, so this contributor
        // cites no clause until one is found. It is fed 0 from the only caller.
        source: 'clause not identified (TODO)',
      ),
    if (largestBarMm > 0)
      CoverContributor(
        mm: largestBarMm,
        what: 'قطر أكبر سيخ',
        source: 'جدول 4-13',
      ),
  ];
  if (list.isEmpty) {
    return const GoverningCover(
      requiredMm: 0,
      contributors: [],
      governing: 'مفيش مدخل',
    );
  }
  var best = list.first;
  for (final c in list) {
    if (c.mm > best.mm) best = c;
  }
  return GoverningCover(
    requiredMm: best.mm,
    contributors: list,
    governing: best.what,
  );
}

