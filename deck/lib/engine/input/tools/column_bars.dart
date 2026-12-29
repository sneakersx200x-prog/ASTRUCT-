// How many longitudinal bars a column's section has to carry, from cl. 6-4-7.
//
// The clause is 6-4-7 «تفاصيل وملاحظات», item و, printed p.6-55 (PDF 246, footer
// «٥٥-٦», read on the page at 800 dpi on 29 December):
//
//   «أكبر مقاس لضلع العمود الذي يوضع به أسياخ في الأركان فقط ٣٠٠ مم، وإلا يجب
//   وضع أسياخ متوسطة على مسافات أقصاها ٢٥٠ مم. ويجب ربط الأسياخ الخاصة به
//   بكانات خاصة إذا زادت المسافة بين الأسياخ المتوسطة والأسياخ المربوطة عن
//   ١٥٠ مم (شكل ٦-٧).»
//
// The clause is not only a maximum spacing. It says a side longer than 300 mm
// may not be detailed with corner bars alone: a 600 x 600 column with four
// bars is four bars at the corners of a 600 mm side, which is what the clause
// forbids, and the section needs intermediate bars whatever its area asks for.
// That is why the rule lives here as a bar count and not as a spacing check
// inside the engine: a design that reads only the area can be under-reinforced
// on every column in the building and still pass every check it runs.
//
// The same page prints the other end of the count - ب: 4 % of the concrete
// section for an interior column, 5 % edge, 6 % corner, 8 % at a lap - and
// أ: never under 0.8 % of the section required, or 0.6 %, with Eq [6-48] and
// Eq [6-49] for slenderness. Those are the engine's existing floors; this file
// is the middle the engine had no rule for.
library;

/// The longest side a column may be detailed with corner bars only, mm.
const double kColumnCornerOnlyMaxSideMm = 300;

/// The greatest distance between longitudinal bars, mm.
///
/// **Centre to centre.** The clause says «مسافات أقصاها ٢٥٠ مم» and does not
/// say which, and the two readings give the same count at every size the app
/// designs except at a boundary. The centre-to-centre reading is the one this
/// file implements, and the open question is recorded in `findings.md`.
const double kColumnBarMaxSpacingMm = 250;

/// Above this distance between an intermediate bar and a tied one, the clause
/// asks for its own ties, mm.
const double kColumnTiedBarSpacingMm = 150;

/// The column's place in the frame, for the clause's ceiling on its steel.
enum ColumnPosition { interior, edge, corner }

/// The greatest longitudinal steel a column may carry, as a fraction of the
/// gross section - cl. 6-4-7 item ب, printed p.6-55: 4 % for an interior
/// column, 5 % edge, 6 % corner, and 8 % at a lap zone.
///
/// It is the other end of the same page as the bar count, and a count that
/// fixes the spacing can push a column over it: a 350 square with the 8 bars
/// the clause forces is 3.2 % at phi 25, and a 300 square at 6 % corner is a
/// lot of steel for a small section. A design that raises the count has to look
/// at this ceiling in the same breath, or it answers one clause by breaking
/// another.
double maxLongitudinalRatio(ColumnPosition position, {bool atLap = false}) {
  if (atLap) return 0.08;
  return switch (position) {
    ColumnPosition.interior => 0.04,
    ColumnPosition.edge => 0.05,
    ColumnPosition.corner => 0.06,
  };
}

/// The longitudinal steel as a fraction of the gross section.
double longitudinalRatio({
  required double bMm,
  required double hMm,
  required int bars,
  required double barDiaMm,
}) {
  final gross = bMm * hMm;
  if (gross <= 0 || bars <= 0 || barDiaMm <= 0) return 0;
  final area = bars * 3.141592653589793 * barDiaMm * barDiaMm / 4;
  return area / gross;
}

/// Whether a section of this side may hold bars at the corners only.
bool cornerBarsOnlyAllowed(double sideMm) => sideMm <= kColumnCornerOnlyMaxSideMm;

/// The bars along one face of a section with [sideMm] between the corner bars'
/// centres, corner bars included.
///
/// A side of 300 mm or less takes the two corner bars and nothing between them.
/// Above that, the clause asks for intermediate bars no more than 250 mm apart,
/// so the gaps are ceil(side / 250) and the bars are one more than the gaps.
int barsAlongFace(double sideMm) {
  if (sideMm.isNaN || sideMm.isInfinite || sideMm <= 0) return 2;
  if (sideMm <= kColumnCornerOnlyMaxSideMm) return 2;
  return (sideMm / kColumnBarMaxSpacingMm).ceil() + 1;
}

/// The longitudinal bars a rectangular section carries when it is detailed to
/// the clause: the four corners, plus the intermediate bars on each face.
///
/// A square section counts the four corners once. The clear spacing that comes
/// out is never more than [kColumnBarMaxSpacingMm], which is the clause's own
/// number and not a rounded one.
({int bars, double spacingMm, bool cornerOnly}) columnLongitudinalLayout({
  required double bMm,
  required double hMm,
}) {
  if (bMm.isNaN || hMm.isNaN || bMm <= 0 || hMm <= 0) {
    return (bars: 0, spacingMm: 0, cornerOnly: false);
  }
  final alongB = barsAlongFace(bMm);
  final alongH = barsAlongFace(hMm);
  // The four corners are counted in both faces, so the total is the two faces
  // minus the four corners they share.
  final bars = alongB * 2 + (alongH - 2) * 2;
  final gaps = alongB > alongH ? alongB - 1 : alongH - 1;
  final spacing = gaps <= 0 ? 0.0 : (bMm > hMm ? bMm : hMm) / gaps;
  return (
    bars: bars,
    spacingMm: spacing,
    cornerOnly: cornerBarsOnlyAllowed(bMm) && cornerBarsOnlyAllowed(hMm),
  );
}
