// The state a punching verdict is in, as a value.
//
// It lives here rather than with the engine because the dictionary reads it
// too: a text that names a verdict is not a design, and an input that imports
// a design to name one is the coupling the layers exist to prevent.

/// The state a verdict is in, as a value.
///
/// It used to be a mark in front of the sentence - U+26A0 fail, U+2713 pass,
/// U+2139 review - and none of the three is in Manrope or in either Plex
/// static, so on a report page each printed as an empty box. A state is not
/// text: the word for it is printed by the layer that knows the reader's
/// language (l10n.dart, punchStateWord), and this engine stays pure Dart.
enum PunchState { pass, fail, review, notComputed }

/// The verdict sentences, verbatim from M294.
const String punchInteriorOnly = 'داخلي فقط | interior only';
const String punchMNotHeld = 'M not held';
const String punchQOk = 'q ≤ qcup';
const String punchQOver = 'q > qcup';

/// The round column's branch, which the workbook has no cell for.
///
/// The workbook carries a circular column only as an input flag - the Formula
/// Audit sheet, row 6771, says the column dimensions are rectangular b/h and
/// that no circular section was inspected - so there is no perimeter and no
/// moment-transfer block to read for it. The concentric capacity is the same
/// equation over the circle's own perimeter, and Eqs 6-20 to 6-23 are not
/// applied to a round section, so a moment that is entered cannot be measured.
/// That is a review, not a pass.
const String punchCircularMoment =
    'round column: the moment transfer is not applied - Eqs 6-20 to 6-23 are '
    'written for a rectangle, and the workbook has no circular section to read';

/// The refusal, when the grade the block divides by is not the project's.
///
/// Capacity goes with sqrt(fcu), so the number this block prints is not a
/// property of punching shear - it is a property of punching shear in a
/// concrete of a given grade. 30 MPa was the app's own, and the screen had no
/// way to say so.
const String punchNoFcu =
    'مش مدخلة: رتبة الخرسانة f_cu | the concrete grade is not entered';

/// His note under the exact block, verbatim from L295.
const String punchExactNote =
    'Eq 6-23 term 1 as printed: d[(c1+d)/6]^3, about 1% of Jcy; the numerator '
    'reading raises Jcy 35% and drops q 26%. Built as printed. C_CD is defined '
    'in neither print (2020 p 6-33, 2025 p 6-30): both define only C_AB, Eq '
    '6-24-b, so C_CD follows by swapping c1 and c2.';

/// The constants the block reads from the rest of the sheet: fcu and gam_c for
/// Eq 4-46, and the three beta values Eq 6-25 names for the column types.
class PunchConfig {
  const PunchConfig({
    // No default, and the reason is a formula: q_cup goes with
    // sqrt(fcu / gamma_c), so a 30 MPa block beside a C40 project prints a
    // capacity 13 % below the concrete it is describing, and nothing on the
    // sheet would say which concrete it used.
    this.fcu,
    this.gammaC = 1.5,
    this.betaInterior = 1.15,
    this.betaEdge = 1.30,
    this.betaCorner = 1.50,
  });

  /// The concrete grade, from the project. Null when the project has not
  /// entered one, and then there is no design.
  final double? fcu;

  /// gamma_c, and the three beta values of Eq 6-25. These are the code's, not
  /// the project's: 1.5 is the partial factor and 1.15/1.30/1.50 are the
  /// factors the clause names for interior, edge and corner. They stay here as
  /// constants.
  final double gammaC;
  final double betaInterior;
  final double betaEdge;
  final double betaCorner;

  /// What the block is missing, named one at a time.
  List<String> get missing => [if (fcu == null) 'the concrete grade f_cu'];

  double betaFor(int columnType) => switch (columnType) {
    1 => betaInterior,
    2 => betaEdge,
    _ => betaCorner,
  };
}
