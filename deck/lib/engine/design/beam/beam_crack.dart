// The beam's crack width, on the section the ultimate design chose.
//
// cl. 4-3-2 and eq [4-83]/[4-84]/[4-85] (printed 4-66/4-67, Table 4-12 p.4-69).
// The arithmetic is `crack_width.dart`, one engine for the whole app; this file
// is the beam's own call of it and the two states a row can be in - computed,
// or refused with the reason it was refused.
//
// It never fills a gap with the lighter answer. A beam with no exposure section
// is not checked against section three, a beam with no service moment is not
// checked at all, and a zero service moment is the same state as no moment: a
// width of 0.000 mm beside a 0.30 mm limit reads as a member that passed, and
// nothing was measured. Every refusal names the input, so the reader knows what
// to enter rather than seeing a green row.
//
// Nothing here prints Arabic or English prose: the reasons are enum members
// with both, and the row's sentence is the shared `crackLine`.

import 'package:astruct/l10n/l10n.dart';
import '../../input/tools/concrete_modulus.dart';
import '../../input/tools/crack_width.dart';

/// Why a beam has no crack width.
///
/// The key is the dictionary's, not a sentence: `lib/engine` carries no Arabic
/// of its own (test/l10n/engine_language_guard_test.dart), and a refusal printed
/// in one language is a refusal the other language cannot show. `label()` asks
/// the dictionary for the reader's words.
enum BeamCrackRefusal {
  section('the section is not set: a width or a depth of zero is not a beam'),
  grades(
    'the beam has no concrete or steel grade, and the crack width follows both',
  ),
  exposure(
    'the exposure condition is not chosen: Table 4-11 gives four and the app '
    'does not pick one',
  ),
  moment(
    'the service moment is not held, so there is nothing that cracks the '
    'section',
  );

  const BeamCrackRefusal(this.key);

  /// The English sentence, which is also the dictionary's key.
  final String key;

  String label() => tr(key);
}

/// Where the modulus came from: the code's Eq [2-1], or a value the caller
/// holds. A row that prints an Ec without saying which one is asking to be
/// trusted about a number nobody chose.
enum BeamCrackEcSource { code, supplied }

/// One beam's crack check.
class BeamCrackResult {
  const BeamCrackResult({
    required this.width,
    required this.ecMpa,
    required this.ecSource,
    this.serviceMomentKnm,
    this.serviceMomentFace,
    this.refusal,
  });

  /// Null when the check was refused, and never a zero-filled result: a
  /// `CrackWidthResult` of zeroes prints, sorts and exports, and says the
  /// opposite of what happened.
  final CrackWidthResult? width;

  final double? ecMpa;
  final BeamCrackEcSource? ecSource;

  /// The moment the width was computed on, kN.m: the service moment the caller
  /// built from its unfactored loads. Carried so a row can print the number the
  /// equation was fed and the combination that produced it, instead of a width
  /// with no moment behind it.
  final double? serviceMomentKnm;

  /// Which face the moment was taken from: 'top (hogging)' or 'bottom
  /// (sagging)'. A crack width without the face named is the same class as a
  /// moment without a combination - the reader cannot tell which steel was
  /// checked, and the two faces carry different steel.
  final String? serviceMomentFace;

  /// Null when the check ran.
  final BeamCrackRefusal? refusal;

  bool get computed => width != null;

  /// The sentence a row prints: the shared crack line, or the refusal in the
  /// reader's language.
  String line() {
    final r = width;
    if (r == null) return refusal!.label();
    return crackLine(r);
  }
}

/// The beam's crack width from its own numbers.
///
/// `ecMpa` is the caller's measured modulus when it has one (a test result, a
/// special concrete); otherwise Eq [2-1]'s 4400 sqrt(fcu) is used and the
/// result says so. That is not a default in the sense the app forbids: the
/// number is the code's, cited to printed 2-23, and it is the same function the
/// rest of the app reads.
/// The least depth at which this section's crack width comes inside its limit.
///
/// The depth search inside `designBeamLine` picks the section on flexure and
/// shear and runs the crack check afterwards, so a beam that passes both can
/// still print a crack wider than جدول (٤-١٢) allows and nothing offered a way
/// out. This re-runs the same check on a deeper section, one step at a time,
/// with the same bars and the same moment: the number it returns is computed,
/// not read off a chart, and it is the depth at which the check itself passes.
///
/// Null when the check cannot run at all (a refusal) or when no depth inside
/// the search passes - the card then says so instead of naming a number.
double? crackRequiredDepthMm({
  required double bMm,
  required double startDepthMm,
  required double coverMm,
  required double barDiaMm,
  required int barCount,
  required double? fcu,
  required double? fy,
  required double? serviceMomentKnm,
  required ExposureSection? section,
  double stepMm = 25,
  int maxSteps = 40,
}) {
  final BeamCrackResult atStart = beamCrack(
    bMm: bMm,
    hMm: startDepthMm,
    coverMm: coverMm,
    barDiaMm: barDiaMm,
    barCount: barCount,
    fcu: fcu,
    fy: fy,
    serviceMomentKnm: serviceMomentKnm,
    section: section,
  );
  if (!atStart.computed) return null;
  for (int i = 1; i <= maxSteps; i++) {
    final double h = startDepthMm + stepMm * i;
    final BeamCrackResult r = beamCrack(
      bMm: bMm,
      hMm: h,
      coverMm: coverMm,
      barDiaMm: barDiaMm,
      barCount: barCount,
      fcu: fcu,
      fy: fy,
      serviceMomentKnm: serviceMomentKnm,
      section: section,
    );
    if (!r.computed) return null;
    if (r.width != null && r.width!.passes) return h;
  }
  return null;
}

BeamCrackResult beamCrack({
  required double bMm,
  required double hMm,
  required double coverMm,
  required double barDiaMm,
  required int barCount,
  required double? fcu,
  required double? fy,
  required double? serviceMomentKnm,
  required ExposureSection? section,
  double? ecMpa,
  bool sustainedLoad = false,
  String? serviceMomentFace,
}) {
  BeamCrackRefusal? refused() {
    if (bMm <= 0 || hMm <= 0 || barCount <= 0 || barDiaMm <= 0) {
      return BeamCrackRefusal.section;
    }
    if (fcu == null || fcu <= 0 || fy == null || fy <= 0) {
      return BeamCrackRefusal.grades;
    }
    if (section == null) return BeamCrackRefusal.exposure;
    if (serviceMomentKnm == null || serviceMomentKnm <= 0) {
      return BeamCrackRefusal.moment;
    }
    return null;
  }

  final refusal = refused();
  if (refusal != null) {
    return BeamCrackResult(
      width: null,
      ecMpa: ecMpa,
      ecSource: ecMpa == null ? null : BeamCrackEcSource.supplied,
      serviceMomentKnm: serviceMomentKnm,
      serviceMomentFace: serviceMomentFace,
      refusal: refusal,
    );
  }

  final fromCode = ecMpa == null || ecMpa <= 0;
  final ec = fromCode ? ecMpaFromCode(fcu: fcu!) : ecMpa!;

  return BeamCrackResult(
    width: crackCheckForRectangularSection(
      section: section!,
      bMm: bMm,
      hMm: hMm,
      coverMm: coverMm,
      barDiaMm: barDiaMm,
      barCount: barCount,
      fcu: fcu!,
      fy: fy!,
      serviceMomentKnm: serviceMomentKnm!,
      ecMpa: ec,
      sustainedLoad: sustainedLoad,
    ),
    ecMpa: ec,
    ecSource: fromCode ? BeamCrackEcSource.code : BeamCrackEcSource.supplied,
    serviceMomentKnm: serviceMomentKnm,
    serviceMomentFace: serviceMomentFace,
  );
}

/// Every input the crack check needs and does not hold, by name.
///
/// [BeamCrackRefusal] says which group stopped the check: a card that prints
/// only that group sends the reader back to the page once per field, when the
/// engine knew all of them before the first trip. The names are dictionary
/// keys, not sentences, because `lib/engine` carries no Arabic of its own.
///
/// A zero is the same state as a missing number here: a cover of 0 mm is not a
/// cover, and a service moment of 0 kN.m is not a moment the section carries.
List<String> crackMissingInputs({
  required double bMm,
  required double hMm,
  required double coverMm,
  required double barDiaMm,
  required int barCount,
  required double? fcu,
  required double? fy,
  required double? serviceMomentKnm,
  required ExposureSection? section,
}) {
  final List<String> missing = <String>[];
  if (bMm <= 0 || hMm <= 0) missing.add('the section width and depth');
  if (coverMm <= 0) missing.add('the cover');
  if (barDiaMm <= 0) missing.add('the bar diameter');
  if (barCount <= 0) missing.add('the number of bars');
  if (fcu == null || fcu <= 0) missing.add('the concrete grade');
  if (fy == null || fy <= 0) missing.add('the steel grade');
  if (serviceMomentKnm == null || serviceMomentKnm <= 0) {
    missing.add('the service moment');
  }
  if (section == null) missing.add('the exposure condition, Table 4-11');
  return missing;
}
