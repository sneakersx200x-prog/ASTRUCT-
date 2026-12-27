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
import '../../input/text/l10n.dart';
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
      nameEn: 'Tensile stress in the section',
      nameAr: arOf('Tensile stress in the section'),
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
      nameEn: 'Minimum steel of sections 3 and 4',
      nameAr: arOf('Minimum steel of sections 3 and 4'),
      value: providedSteelRatioPercent,
      limit: rhoMin,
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
