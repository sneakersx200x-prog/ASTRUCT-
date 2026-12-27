// ---------------------------------------------------------------------------
// بند ٩، ص.٦-٧، من 6-2-1-2-3 «التسليح»:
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

  /// The line the screen prints, with the substitution written out: Arabic
  /// first and its English twin beside it, because the screen is one language at
  /// a time and this sentence carries numbers in both.
  String get lineAr {
    if (!applies) {
      return 'مفيش شبكة علوية من بند ٩: السمك ${_f(thicknessMm)} مم مش أكبر من ١٦٠ مم';
    }
    // Every number carries its own unit and its own equals sign: a bare figure
    // after a unit label reads as part of that label, and «٥ أسياخ ٨ مم/م 251.3»
    // is two numbers with one unit between them.
    final String which = fractionGoverns ? 'النسبة' : 'الأرضية';
    return 'شبكة علوية بند ٩ (ص.٦-٧): مطلوب ${_f(requiredMm2PerM)} مم²/م. '
        'الشرطان: ٢٠٪ من الرئيسي = ${_f(fractionMm2PerM)} مم²/م، '
        'وأرضية ٥ أسياخ ٨ مم/م = ${_f(floorMm2PerM)} مم²/م، والحاكم $which. '
        '(الرئيسي ${_f(mainMm2PerM)} مم²/م، والسمك ${_f(thicknessMm)} مم > ١٦٠ مم. '
        'و«الرئيسي» هنا قراية: التسليح الموجب في منتصف البحر، مش نص الورق)';
  }

  String get lineEn {
    if (!applies) {
      return 'No top mesh from clause 9: thickness ${_f(thicknessMm)} mm is not over 160 mm';
    }
    final String which = fractionGoverns ? 'share' : 'floor';
    return 'Top mesh, clause 9 (p.6-7): required ${_f(requiredMm2PerM)} mm²/m. '
        'Its two legs: 20% of the main steel = ${_f(fractionMm2PerM)} mm²/m, '
        'and the 5 φ8/m floor = ${_f(floorMm2PerM)} mm²/m, and the $which governs. '
        '(main ${_f(mainMm2PerM)} mm²/m, thickness ${_f(thicknessMm)} mm > 160 mm. '
        'Main here is a reading: the sagging steel at mid-span, not half the page)';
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

/// What a bar line the engineer has called actually provides, mm²/m:
/// one bar's area times the number of bars in a metre.
///
/// A spacing of zero or less is not a bar line, and this returns zero rather
/// than infinity; the caller checks the inputs before it gets here, and a zero
/// from here is never read as "no mesh provided" - that is `null`'s job.
double slabTopMeshProvidedMm2PerM({
  required double diameterMm,
  required double spacingMm,
}) {
  if (diameterMm <= 0 || spacingMm <= 0) return 0;
  final double oneBar = math.pi * diameterMm * diameterMm / 4;
  return oneBar * 1000 / spacingMm;
}

/// Why a verdict could not be reached. A key, not a sentence: the screen
/// translates it, and the engine carries no language in a key.
enum SlabTopMeshMissing {
  /// The engineer has not called the top mesh yet, so there is nothing to
  /// measure. Not zero: zero would say the slab has no mesh.
  providedSteel,
}

/// Where a top mesh stands against بند ٩.
enum SlabTopMeshState {
  /// The clause does not reach this slab: 160 mm or under.
  notRequired,
  meets,
  fails,
  cannotBeChecked,
}

/// بند ٩ against the mesh the engineer has actually called.
///
/// The clause gives a floor, so the only question it can answer is whether the
/// called mesh is at or above it. A mesh nobody called is not a failure and not
/// a zero: it is [SlabTopMeshState.cannotBeChecked] with the reason named, which
/// is the same shape every other missing input in this app takes.
class SlabTopMeshVerdict {
  const SlabTopMeshVerdict({
    required this.state,
    required this.requiredMm2PerM,
    required this.thicknessMm,
    this.providedMm2PerM,
    this.shortfallMm2PerM = 0,
    this.missing,
  });

  final SlabTopMeshState state;
  final double requiredMm2PerM;
  final double thicknessMm;
  final double? providedMm2PerM;

  /// How much the called mesh is short by, zero unless the state is [fails].
  final double shortfallMm2PerM;
  final SlabTopMeshMissing? missing;

  /// The verdict as the screen prints it: Arabic, and its English twin beside
  /// it, so a page set to English never draws an Arabic judgement.
  String get lineAr => switch (state) {
    SlabTopMeshState.notRequired =>
      'مفيش حكم من بند ٩: السمك ${_f(thicknessMm)} مم مش أكبر من ١٦٠ مم',
    SlabTopMeshState.cannotBeChecked =>
      'مفيش حكم: الشبكة العلوية مش مدخلة، والبند بيطلب ${_f(requiredMm2PerM)} مم²/م '
          '(بند ٩، ص.٦-٧)',
    SlabTopMeshState.meets =>
      'الشبكة العلوية ${_f(providedMm2PerM!)} مم²/م ≥ المطلوب ${_f(requiredMm2PerM)} مم²/م '
          '— مطابق لبند ٩ (ص.٦-٧)',
    SlabTopMeshState.fails =>
      'الشبكة العلوية ${_f(providedMm2PerM!)} مم²/م أقل من المطلوب ${_f(requiredMm2PerM)} مم²/م '
          '— ناقص ${_f(shortfallMm2PerM)} مم²/م (بند ٩، ص.٦-٧)',
  };

  String get lineEn => switch (state) {
    SlabTopMeshState.notRequired =>
      'No verdict from clause 9: thickness ${_f(thicknessMm)} mm is not over 160 mm',
    SlabTopMeshState.cannotBeChecked =>
      'No verdict: the top mesh is not entered, and the clause asks '
          '${_f(requiredMm2PerM)} mm²/m (clause 9, p.6-7)',
    SlabTopMeshState.meets =>
      'Top mesh ${_f(providedMm2PerM!)} mm²/m ≥ the required '
          '${_f(requiredMm2PerM)} mm²/m - meets clause 9 (p.6-7)',
    SlabTopMeshState.fails =>
      'Top mesh ${_f(providedMm2PerM!)} mm²/m is below the required '
          '${_f(requiredMm2PerM)} mm²/m - short ${_f(shortfallMm2PerM)} mm²/m '
          '(clause 9, p.6-7)',
  };

  static String _f(double v) => v.toStringAsFixed(1);
}

/// بند ٩ for one direction, against the mesh called for it.
///
/// [providedMm2PerM] is null until the engineer calls a bar line: a mesh nobody
/// entered has no area, and inventing one would turn "not asked yet" into
/// "checked and passing".
SlabTopMeshVerdict slabTopMeshVerdict({
  required SlabTopMeshRequirement requirement,
  required double? providedMm2PerM,
}) {
  if (!requirement.applies) {
    return SlabTopMeshVerdict(
      state: SlabTopMeshState.notRequired,
      requiredMm2PerM: 0,
      thicknessMm: requirement.thicknessMm,
      providedMm2PerM: providedMm2PerM,
    );
  }
  final double required = requirement.requiredMm2PerM;
  if (providedMm2PerM == null) {
    return SlabTopMeshVerdict(
      state: SlabTopMeshState.cannotBeChecked,
      requiredMm2PerM: required,
      thicknessMm: requirement.thicknessMm,
      missing: SlabTopMeshMissing.providedSteel,
    );
  }
  final double provided = providedMm2PerM;
  if (provided >= required) {
    return SlabTopMeshVerdict(
      state: SlabTopMeshState.meets,
      requiredMm2PerM: required,
      thicknessMm: requirement.thicknessMm,
      providedMm2PerM: provided,
    );
  }
  return SlabTopMeshVerdict(
    state: SlabTopMeshState.fails,
    requiredMm2PerM: required,
    thicknessMm: requirement.thicknessMm,
    providedMm2PerM: provided,
    shortfallMm2PerM: required - provided,
  );
}
