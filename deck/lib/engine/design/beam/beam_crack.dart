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

import '../../input/text/language.dart';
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
    'the exposure section is not chosen: Table 4-11 gives four and the app does '
    'not pick one',
  ),
  moment(
    'the service moment is not held, so there is nothing that cracks the '
    'section',
  );

  const BeamCrackRefusal(this.key);

  /// The English sentence, which is also the dictionary's key.
  final String key;

  String label() => translateKey(key);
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
    this.refusal,
  });

  /// Null when the check was refused, and never a zero-filled result: a
  /// `CrackWidthResult` of zeroes prints, sorts and exports, and says the
  /// opposite of what happened.
  final CrackWidthResult? width;

  final double? ecMpa;
  final BeamCrackEcSource? ecSource;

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
  );
}
