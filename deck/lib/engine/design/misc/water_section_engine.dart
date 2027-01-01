// The water-retaining section check of 4-3-2-7, read off ص.4-73..4-75.
//
// For a member of «القسمين الثالث والرابع» the clause works a section whole
// (uncracked) under service loads and holds its tensile stress to a limit:
//
//   n = E_s/E_c = 10                                                  [4-87]
//   f_ct = [f_ct(N) + f_ct(M)] <= f_ctr / (eta1 eta)                  [4-88]
//   t_v = t [1 + (f_ct(N)/f_ct(M))]                                   [4-89]
//
// with eta1 eta from جدول (4-16) ص.4-75: 1.00 / 1.20 / 1.30 / 1.40 for
// t_v <= 100 / <= 200 / <= 400 / >= 600 mm, and f_ctr «إجهاد حد التشخير
// للخرسانة المعرضة للشد … من المعادلة (4-71-ب)».
//
// The eta table is a step function and it is carried as one. The reference tab
// used the straight line 0.0005 t_v + 1.1 instead: it meets the table at 200,
// 400 and 600 mm and sits above it below 200 (1.15 against 1.00), so it errs
// safe - and it is still not the code. See deck/specs/not-portable.md.
//
// f_ctr is an argument: Eq [4-71-ب] has not been read, so no formula for it is
// written here. n = 10 is printed, so it is a constant.
import '../../results/check.dart';
import '../../results/source_ref.dart';

/// «n = E_s/E_c = 10» — Eq [4-87], ص.4-74.
const double kWaterModularRatio = 10;

/// The minimum steel of 4-3-2-7-هـ, ص.4-75: 0.15 % at 200 mm and below, 0.30 %
/// at 600 mm and above, linear between, per face and per direction.
const double kWaterRhoMinSmall = 0.15;
const double kWaterRhoMinLarge = 0.30;
const double kWaterThinMm = 200;
const double kWaterThickMm = 600;

/// eta1 eta from جدول (4-16), ص.4-75, as the step table it is.
double waterEtaFromTable(double tvMm) {
  if (tvMm <= 100) return 1.00;
  if (tvMm <= 200) return 1.20;
  if (tvMm <= 400) return 1.30;
  return 1.40;
}

/// The effective thickness of Eq [4-89], ص.4-75.
///
/// A section with no moment has no t_v in the clause's sense: the stress is
/// uniform and the table's smallest value applies, so the function answers the
/// thinnest case rather than dividing by zero.
double waterEffectiveThickness({
  required double tMm,
  required double axialStressNPerMm2,
  required double bendingStressNPerMm2,
}) {
  if (bendingStressNPerMm2 == 0) return 100;
  final ratio = axialStressNPerMm2 / bendingStressNPerMm2;
  final tv = tMm * (1 + ratio);
  return tv <= 0 ? 0 : tv;
}

/// The demand of Eq [4-88]: f_ct(N) + f_ct(M), in N/mm2.
double waterTensileStress({
  required double axialStressNPerMm2,
  required double bendingStressNPerMm2,
}) => axialStressNPerMm2 + bendingStressNPerMm2;

/// The limit of Eq [4-88]: f_ctr / (eta1 eta).
double waterTensileLimit({
  required double fctrNPerMm2,
  required double tvMm,
}) => fctrNPerMm2 / waterEtaFromTable(tvMm);

/// rho_min for a wall or a suspended slab of sections 3 and 4, in percent, from
/// 4-3-2-7-هـ ص.4-75.
double waterRhoMinPercent(double tMm) {
  if (tMm < kWaterThinMm) return kWaterRhoMinSmall;
  if (tMm > kWaterThickMm) return kWaterRhoMinLarge;
  final span = kWaterThickMm - kWaterThinMm;
  return kWaterRhoMinSmall +
      (tMm - kWaterThinMm) / span * (kWaterRhoMinLarge - kWaterRhoMinSmall);
}

/// The two rows the section screen shows: the tensile stress against its limit,
/// and the minimum steel for the thickness.
List<Check> waterSectionChecks({
  required double fctrNPerMm2,
  required double axialStressNPerMm2,
  required double bendingStressNPerMm2,
  required double tMm,
  double? providedSteelRatioPercent,
}) {
  final tv = waterEffectiveThickness(
    tMm: tMm,
    axialStressNPerMm2: axialStressNPerMm2,
    bendingStressNPerMm2: bendingStressNPerMm2,
  );
  final demand = waterTensileStress(
    axialStressNPerMm2: axialStressNPerMm2,
    bendingStressNPerMm2: bendingStressNPerMm2,
  );
  final limit = waterTensileLimit(fctrNPerMm2: fctrNPerMm2, tvMm: tv);
  final rhoMin = waterRhoMinPercent(tMm);

  return <Check>[
    Check(
      id: 'water.tensileStress',
      nameKey: 'Tensile stress in the section',
      value: demand,
      limit: limit,
      unit: 'N/mm2',
      atMost: true,
      verdict: demand <= limit ? CheckVerdict.pass : CheckVerdict.fail,
      source: const SourceRef.code('4-3-2-7-ب', page: '4-74'),
      noteEn:
          'f_ct = f_ct(N)+f_ct(M) <= f_ctr/(eta1 eta), Eq [4-88]; t_v = '
          '${tv.toStringAsFixed(0)} mm, eta = ${waterEtaFromTable(tv)} from Table (4-16), p.4-75',
      noteAr:
          'f_ct = f_ct(N)+f_ct(M) <= f_ctr/(eta1 eta), Eq [4-88]; t_v = '
          '${tv.toStringAsFixed(0)} mm, eta = ${waterEtaFromTable(tv)} from Table (4-16), p.4-75',
    ),
    Check(
      id: 'water.minimumSteel',
      nameKey: 'Minimum steel of sections 3 and 4',
      value: providedSteelRatioPercent,
      limit: rhoMin,
      provided: providedSteelRatioPercent,
      requirement: rhoMin,
      unit: '%',
      verdict: providedSteelRatioPercent == null
          ? CheckVerdict.notComputed
          : (providedSteelRatioPercent >= rhoMin
                ? CheckVerdict.pass
                : CheckVerdict.fail),
      source: const SourceRef.code('4-3-2-7-هـ', page: '4-75'),
      noteEn: '0.15 % at 200 mm, 0.30 % at 600 mm, linear between, per face and direction',
      noteAr: '0.15 % at 200 mm, 0.30 % at 600 mm, linear between, per face and direction',
    ),
  ];
}

/// One row of the section's card: what it is, the number, the unit, where the
/// number came from, and the verdict when the row is a check.
///
/// The card is data and not a widget: nothing under lib/engine draws, and the
/// screen that renders this reads the same rows a test reads.
class WaterCardRow {
  const WaterCardRow({
    required this.labelKey,
    this.value,
    required this.unit,
    required this.source,
    this.verdict,
    this.noteKey,
  });

  /// The dictionary key the screen translates. English, like every key.
  final String labelKey;

  /// The number, when the row has one. A row that states a fact - the section
  /// the table puts a tank in, the code having no chapter for a tank - carries
  /// no value at all: a zero beside a sentence reads as a measurement of it,
  /// and there is nothing there to measure.
  final double? value;
  final String unit;
  final SourceRef source;

  /// Null on a row that states a number rather than judging it.
  final CheckVerdict? verdict;

  /// The sentence under the row, when the number alone does not say it.
  final String? noteKey;
}

/// The two stresses the section carries, in N/mm2: the axial force over the
/// whole area and the moment over the section modulus b t^2 / 6.
///
/// The clause names the two stresses and does not say how they are worked out.
/// The elastic section is the method the sheet uses, and the card prints it as
/// a method instead of dressing it as a clause.
({double axial, double bending}) waterSectionStresses({
  required double bMm,
  required double tMm,
  required double axialKn,
  required double momentKnm,
}) {
  final double area = bMm * tMm;
  final double modulus = bMm * tMm * tMm / 6;
  return (
    axial: area <= 0 ? 0 : axialKn * 1000 / area,
    bending: modulus <= 0 ? 0 : momentKnm * 1e6 / modulus,
  );
}

/// The section of table (4-11) a water tank falls in, read off the table and
/// not chosen here: printed p.4-68 sorts elements by the exposure of their
/// tension faces, and its third section names «خزانات المياه» among the faces
/// exposed to harmful factors.
///
/// Clause 4-3-2-7, p.4-73, is written for «منشآت القسمين الثالث والرابع», so a
/// tank is inside its scope - which is why the section's checks above apply to
/// it at all.
const int kWaterTankExposureSection = 3;

/// What the code does and does not say about a tank, as two rows.
///
/// The first is a reading of the table. The second is the admission: the 2025
/// index has nine chapters and none of them is for tanks or silos, so the wall,
/// the base and the water pressure are the office's practice. That row carries
/// no clause number, because there is none to carry.
List<WaterCardRow> waterTankClassificationRows() => <WaterCardRow>[
  const WaterCardRow(
    labelKey: 'Exposure section of table (4-11)',
    value: 3,
    unit: '',
    source: SourceRef.code('4-2-3-2', page: '4-68'),
    noteKey:
        'Table (4-11) sorts elements by the exposure of their tension faces, '
        'and its third section names water tanks',
  ),
  const WaterCardRow(
    labelKey: 'A tank as a structure',
    unit: '',
    source: SourceRef.office(
      'the 2025 index has no tank or silo chapter; the wall, the base and the '
      'water pressure are office practice',
    ),
    verdict: CheckVerdict.silent,
    noteKey: 'Not in the code, office practice',
  ),
];

/// The rows the water section card shows, in reading order.
///
/// The classification is the last row and it is a statement, not a number: the
/// 2025 code has no chapter for tanks or silos - its nine chapters are general,
/// materials, general design considerations, the ultimate limit state,
/// prestressed concrete, analysis and element details, detailing, quality
/// control and execution - so the section is designed under the crack chapter's
/// sections 3 and 4 and the card says the code is silent on the structure. The
/// previous edition is not in our hands, so that silence is recorded as not
/// checked rather than as silence.
List<WaterCardRow> waterSectionCard({
  required double fctrNPerMm2,
  required double axialStressNPerMm2,
  required double bendingStressNPerMm2,
  required double tMm,
  double? providedSteelRatioPercent,
}) {
  final tv = waterEffectiveThickness(
    tMm: tMm,
    axialStressNPerMm2: axialStressNPerMm2,
    bendingStressNPerMm2: bendingStressNPerMm2,
  );
  final eta = waterEtaFromTable(tv);
  final checks = waterSectionChecks(
    fctrNPerMm2: fctrNPerMm2,
    axialStressNPerMm2: axialStressNPerMm2,
    bendingStressNPerMm2: bendingStressNPerMm2,
    tMm: tMm,
    providedSteelRatioPercent: providedSteelRatioPercent,
  );
  return <WaterCardRow>[
    WaterCardRow(
      labelKey: 'Concrete tensile strength f_ctr',
      value: fctrNPerMm2,
      unit: 'N/mm2',
      source: const SourceRef.code('4-3-2-7', page: '4-74'),
    ),
    WaterCardRow(
      labelKey: 'Tensile stress from the axial force',
      value: axialStressNPerMm2,
      unit: 'N/mm2',
      source: const SourceRef.method('transformed section, n = 10, Eq [4-87]'),
    ),
    WaterCardRow(
      labelKey: 'Tensile stress from the moment',
      value: bendingStressNPerMm2,
      unit: 'N/mm2',
      source: const SourceRef.method('transformed section, n = 10, Eq [4-87]'),
    ),
    WaterCardRow(
      labelKey: 'Effective thickness t_v',
      value: tv,
      unit: 'mm',
      source: const SourceRef.code('4-3-2-7-ب', page: '4-75'),
    ),
    WaterCardRow(
      labelKey: 'Factor eta1 eta',
      value: eta,
      unit: '',
      source: const SourceRef.code('4-3-2-7-ب', page: '4-75'),
    ),
    WaterCardRow(
      labelKey: 'Tensile stress against its limit',
      value: checks[0].value ?? 0,
      unit: 'N/mm2',
      source: checks[0].source,
      verdict: checks[0].verdict,
    ),
    WaterCardRow(
      labelKey: 'Minimum steel of sections 3 and 4',
      value: checks[1].limit ?? 0,
      unit: '%',
      source: checks[1].source,
      verdict: checks[1].verdict,
    ),
    WaterCardRow(
      labelKey: 'The code on a tank as a structure',
      unit: '',
      source: const SourceRef.office(
        'the 2025 code has no tank or silo chapter; the previous edition is not '
        'in our hands, so its silence is not checked',
      ),
      verdict: CheckVerdict.silent,
    ),
  ];
}

/// The minimum steel of a tank wall, 4-3-2-7 item هـ, p.4-75: 0.15 per cent of
/// the section where the wall is thinner than 200 mm and 0.30 per cent where it
/// is thicker than 600 mm, and the clause says to interpolate between the two
/// on the thickness. Read off the print, which gives the two ends and the
/// straight line between them.
double tankWallMinRatioPercent(double thicknessMm) {
  if (thicknessMm <= 200) return 0.15;
  if (thicknessMm >= 600) return 0.30;
  return 0.15 + (thicknessMm - 200) / 400 * (0.30 - 0.15);
}
