// The legs of a stirrup, from the width of the beam that carries it.
//
// cl 4-2-2-1-6-b: a web 400 mm or wider is detailed with four branches, not
// two. The rule lives in one place because two engines design beams - the
// section search in design/beam/beam_design.dart and the panelled-beam engine
// in design/beam/panelled_beams.dart - and the panelled engine had a two-leg
// stirrup written into its Eq [4-34] spacing. The same 500 mm beam came out of
// the two engines with half the steel crossing the crack in one of them.
library;

/// The leg counts a beam's stirrups may be detailed with.
const List<double> kStirrupLegOptions = <double>[2, 4];

/// The fewest legs a beam of this width is detailed with, by cl 4-2-2-1-6-b.
///
/// Below 400 mm one closed link: two legs. At 400 mm and wider, four branches.
/// A caller that has more bars in a layer than this returns still has to say so
/// - the leg count is the clause's floor, not a promise that every bar sits on
/// a leg.
double stirrupLegsForWidth(double widthMm) =>
    widthMm >= 400 ? 4.0 : 2.0;
