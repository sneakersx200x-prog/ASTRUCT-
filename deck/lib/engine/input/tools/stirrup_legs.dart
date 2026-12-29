// The legs of a stirrup, from the section of the beam that carries it.
//
// cl 4-2-2-1-6-ب, printed p.4-23: a web 400 mm or wider, **or** a web wider
// than the beam is deep, is detailed with four branches and the branch spacing
// does not exceed 250 mm. The rule lives in one place because two engines
// design beams - the section search in design/beam/beam_design.dart and the
// panelled-beam engine in design/beam/panelled_beams.dart - and the panelled
// engine had a two-leg stirrup written into its Eq [4-34] spacing. The same
// 500 mm beam came out of the two engines with half the steel crossing the
// crack in one of them.
library;

/// The leg counts a beam's stirrups may be detailed with.
const List<double> kStirrupLegOptions = <double>[2, 4];

/// The width the clause's first condition turns on, in mm.
const double kStirrupLegsWidthMm = 400;

/// The ceiling the clause puts on the spacing of the branches, in mm.
const double kStirrupBranchSpacingMm = 250;

/// The fewest legs a beam of this section is detailed with, by cl 4-2-2-1-6-ب.
///
/// The clause prints two conditions joined by "or", and either one asks for
/// four branches: a web 400 mm or wider, or a web wider than the beam is deep.
/// Below both, one closed link: two legs.
///
/// [depthMm] is the beam's overall depth, not its effective depth - the clause
/// says «ارتفاعها», the height of the section. A caller that does not pass it
/// gets the width condition alone, and that is a gap in the call, not a rule:
/// a 300 mm web on a 250 mm beam is four branches by the clause and two by a
/// width-only reading.
///
/// A caller that has more bars in a layer than this returns still has to say so
/// - the leg count is the clause's floor, not a promise that every bar sits on
/// a leg.
double stirrupLegsForWidth(double widthMm, {double depthMm = 0}) {
  final wide = widthMm >= kStirrupLegsWidthMm;
  final widerThanDeep = depthMm > 0 && widthMm > depthMm;
  return wide || widerThanDeep ? 4.0 : 2.0;
}
