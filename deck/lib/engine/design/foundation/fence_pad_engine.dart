// A fence post's pad: the soil pressure under it, and the plain-concrete layer
// beneath the reinforced one.
//
// What this is: one pad under one post, carrying a vertical load and a moment on
// service loads. Not a fence. A fence is a run with wind on a panel, post
// spacing and continuity, and none of that is here.
//
// The reinforced design is footing_engine's job and is not repeated: this file
// sizes the pressure, says whether the pad lifts off the soil at one edge, and
// carries the plain-concrete layer the reference tab prints.
//
// The plain-concrete layer has **no clause**. Chapters 1 to 9 of the 2025 code
// were mapped and none of them is about plain concrete: not 6 (its sections are
// 6-1 to 6-11) and not 7 (7-1 to 7-6). So the layer is sized, and its row says
// in words that the code is silent and that this is site practice - it is not
// dressed as a code value and it is not left without a word either.
import 'package:astruct/l10n/l10n.dart';
import '../../results/check.dart';
import '../../results/source_ref.dart';

/// The pressure under a pad carrying N and M on service loads.
///
/// The soil pressure is linear over a rigid pad, which is mechanics and not a
/// clause: q = N/(B L) +/- 6 M/(B L^2). The pad is rigid in this reading, and a
/// pad that is not would need the stiffness test of 6-7-3-2 - out of scope for
/// one post.
class FencePadPressure {
  const FencePadPressure({
    required this.qMaxKPa,
    required this.qMinKPa,
    required this.eccentricityM,
    required this.kernLimitM,
    required this.liftsOff,
    required this.minimumLengthNoTensionM,
  });

  final double qMaxKPa, qMinKPa;

  /// e = M/N.
  final double eccentricityM;

  /// L/6: inside it the whole pad bears, outside it one edge lifts.
  final double kernLimitM;

  /// True when the resultant is outside the kern.
  final bool liftsOff;

  /// The length at which e = L/6, i.e. 6 e. The length a pad needs to bear on
  /// its whole area, before any redistribution.
  final double minimumLengthNoTensionM;
}

FencePadPressure fencePadPressure({
  required double nwKN,
  required double mwKNm,
  required double widthM,
  required double lengthM,
}) {
  if (nwKN <= 0 || widthM <= 0 || lengthM <= 0) {
    return const FencePadPressure(
      qMaxKPa: double.nan,
      qMinKPa: double.nan,
      eccentricityM: double.nan,
      kernLimitM: double.nan,
      liftsOff: false,
      minimumLengthNoTensionM: double.nan,
    );
  }
  final area = widthM * lengthM;
  final axial = nwKN / area;
  final bending = 6 * mwKNm / (widthM * lengthM * lengthM);
  final e = mwKNm / nwKN;
  final kern = lengthM / 6;
  return FencePadPressure(
    qMaxKPa: axial + bending,
    qMinKPa: axial - bending,
    eccentricityM: e,
    kernLimitM: kern,
    liftsOff: e > kern,
    minimumLengthNoTensionM: 6 * e,
  );
}

/// The rows the pad's card shows: the pressure against the allowable, the kern,
/// and the plain-concrete layer.
List<Check> fencePadChecks({
  required double nwKN,
  required double mwKNm,
  required double widthM,
  required double lengthM,
  required double qAllKPa,
  double? pcExtensionMm,
  double? pcThicknessMm,
}) {
  final p = fencePadPressure(
    nwKN: nwKN,
    mwKNm: mwKNm,
    widthM: widthM,
    lengthM: lengthM,
  );
  return <Check>[
    Check(
      nameEn: 'Maximum soil pressure',
      nameAr: arOf('Maximum soil pressure'),
      value: p.qMaxKPa,
      limit: qAllKPa,
      unit: 'kPa',
      atMost: true,
      verdict: p.qMaxKPa.isNaN
          ? CheckVerdict.notComputed
          : (p.qMaxKPa <= qAllKPa ? CheckVerdict.pass : CheckVerdict.fail),
      source: const SourceRef.entered('q_all from the geotechnical report'),
      noteEn:
          'q = N/(B L) + 6 M/(B L^2) on service loads; the allowable pressure '
          'is the report\'s, not the code\'s',
      noteAr:
          'q = N/(B L) + 6 M/(B L^2) on service loads; the allowable pressure '
          'is the one the geotechnical report gives, not a code value',
    ),
    Check(
      nameEn: 'The pad bears on its whole area',
      nameAr: arOf('The pad bears on its whole area'),
      value: p.eccentricityM,
      limit: p.kernLimitM,
      unit: 'm',
      atMost: true,
      verdict: p.eccentricityM.isNaN
          ? CheckVerdict.notComputed
          : (p.liftsOff ? CheckVerdict.review : CheckVerdict.pass),
      source: const SourceRef.method('e against L/6, the kern of a rigid pad'),
      noteEn: p.liftsOff
          ? 'the resultant is outside the kern: one edge lifts, and the pad '
                'needs ${p.minimumLengthNoTensionM.toStringAsFixed(2)} m to bear '
                'on its whole area. Redistributing the pressure is the sheet\'s '
                'rule and has no clause'
          : 'the resultant is inside the kern',
      noteAr: p.liftsOff
          ? 'the resultant is outside the kern: one edge lifts, and the pad '
                'needs ${p.minimumLengthNoTensionM.toStringAsFixed(2)} m to bear '
                'on its whole area'
          : 'the resultant is inside the kern',
    ),
    Check(
      nameEn: 'Plain-concrete layer',
      nameAr: arOf('Plain-concrete layer'),
      qualitative: true,
      value: null,
      limit: null,
      verdict: CheckVerdict.silent,
      source: const SourceRef.office(
        'the code is silent on a plain-concrete layer: chapters 1-9 were mapped '
        'and none is about plain concrete. Sized as site practice, not as a code '
        'check',
      ),
      noteEn: pcExtensionMm == null || pcThicknessMm == null
          ? 'not sized: the extension and the thickness are the engineer\'s'
          : 'extension ${pcExtensionMm.toStringAsFixed(0)} mm each side, '
                'thickness ${pcThicknessMm.toStringAsFixed(0)} mm',
      noteAr: pcExtensionMm == null || pcThicknessMm == null
          ? 'not sized: the extension and the thickness are the engineer\'s'
          : 'extension ${pcExtensionMm.toStringAsFixed(0)} mm each side, '
                'thickness ${pcThicknessMm.toStringAsFixed(0)} mm',
    ),
  ];
}

/// The plain-concrete layer's dimensions from the reinforced pad and the
/// engineer's extension, which is site practice and carries no clause.
({double widthM, double lengthM, double thicknessMm}) plainConcreteLayer({
  required double padWidthM,
  required double padLengthM,
  required double extensionMm,
  required double thicknessMm,
}) => (
  widthM: padWidthM + 2 * extensionMm / 1000,
  lengthM: padLengthM + 2 * extensionMm / 1000,
  thicknessMm: thicknessMm,
);
