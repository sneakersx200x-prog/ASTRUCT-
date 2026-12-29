// ---------------------------------------------------------------------------
// بند ٩، ص.6-٧، من 6-2-1-2-3 «التسليح»:
//
//   «يجب وضع شبكة علوية في البلاطات ذات سمك أكبر من ١٦٠ مم لا تقل عن ٢٠٪ من
//    التسليح الرئيسي في كل اتجاه وبحد أدنى ٥ أسياخ ٨ مم/م.»
//
// Read at 400 dpi from PDF 198. The clause is two floors in one sentence: a
// share of the main steel (20 %) and an absolute floor (5 φ8 per metre), and
// the greater of the two is what the mesh has to be. Both are per metre and per
// direction, so the check runs once for the short direction and once for the
// long one.
//
// The clause is silent on what "main steel" means; the reading taken here is the
// sagging steel at mid-span of that direction, because that is the steel the
// section is designed around. It is a reading, not a printed word, and the note
// says so.
// ---------------------------------------------------------------------------

import 'dart:math' as math;

/// The thickness above which the clause asks for a top mesh, mm.
const double kSlabTopMeshThicknessMm = 160;

/// The share of the main steel the mesh has to reach, بند ٩.
const double kSlabTopMeshFraction = 0.2;

/// The clause's absolute floor: five 8 mm bars per metre, mm²/m.
/// 5 × π × 8² / 4 = 251.33 mm²/m.
final double kSlabTopMeshFloorMm2PerM = 5 * math.pi * 8 * 8 / 4;

/// Whether the clause reaches this slab at all: thickness greater than 160 mm.
bool slabTopMeshApplies(double thicknessMm) =>
    thicknessMm > kSlabTopMeshThicknessMm;

/// The top mesh بند ٩ asks for in one direction: the greater of 20 % of the
/// main steel and 5 φ8/m, and nothing at or under 160 mm.
class SlabTopMeshRequirement {
  const SlabTopMeshRequirement({
    required this.applies,
    required this.thicknessMm,
    required this.mainMm2PerM,
    required this.fractionMm2PerM,
    required this.floorMm2PerM,
    required this.requiredMm2PerM,
  });

  final bool applies;
  final double thicknessMm;
  final double mainMm2PerM;
  final double fractionMm2PerM;
  final double floorMm2PerM;

  /// Zero where the clause does not reach the slab.
  final double requiredMm2PerM;

  /// True where the 20 % share, not the 5 φ8 floor, set the number.
  bool get fractionGoverns => applies && fractionMm2PerM > floorMm2PerM;

  /// The line the screen prints, with the substitution written out.
  String get line {
    if (!applies) {
      return 'مفيش شبكة علوية من بند 9: السمك ${_f(thicknessMm)} مم مش أكبر من 160 مم';
    }
    final which = fractionGoverns
        ? '20٪ من الرئيسي ${_f(fractionMm2PerM)} أكبر من أرضية 5 أسياخ 8 مم/م ${_f(floorMm2PerM)}'
        : 'أرضية 5 أسياخ 8 مم/م ${_f(floorMm2PerM)} أكبر من 20٪ من الرئيسي ${_f(fractionMm2PerM)}';
    return 'شبكة علوية بند 9 (ص.⁦6⁩-7): مطلوب ${_f(requiredMm2PerM)} مم²/م — \u2066$which\u2069 '
        '(الرئيسي ${_f(mainMm2PerM)} مم²/م، والسمك ${_f(thicknessMm)} مم > 160). '
        'و«الرئيسي» هنا قراية: التسليح الموجب في منتصف البحر، مش نص الورق';
  }

  static String _f(double v) => v.toStringAsFixed(1);
}

/// بند ٩ for one direction. [mainMm2PerM] is the main steel of that direction.
SlabTopMeshRequirement slabTopMeshRequirement({
  required double thicknessMm,
  required double mainMm2PerM,
}) {
  final applies = slabTopMeshApplies(thicknessMm);
  final fraction = kSlabTopMeshFraction * mainMm2PerM;
  final floor = kSlabTopMeshFloorMm2PerM;
  return SlabTopMeshRequirement(
    applies: applies,
    thicknessMm: thicknessMm,
    mainMm2PerM: mainMm2PerM,
    fractionMm2PerM: fraction,
    floorMm2PerM: floor,
    requiredMm2PerM: applies ? math.max(fraction, floor) : 0,
  );
}
