/// The smallest scale each drawing may print at, and the room it keeps around
/// itself.
///
/// One place, because a floor and the drawing it protects are one statement:
/// the floor says "this drawing needs at least this much height", and the
/// drawing computes the scale it can reach from the height it was given, less
/// the pad it keeps for its own labels. When the pad below changed and the
/// floor above did not, the floor stopped being true - and nothing failed, the
/// page just printed a drawing smaller than the sheet promised.
///
/// The values below were measured against what the set prints today, and the
/// measurement lives in this repository's history, not in a file: a table of
/// them was referred to for a while and never written, which made twelve
/// numbers look like rules while nothing read them.
library;

/// Points per millimetre, at 72 pt to the inch. A floor converts the member's
/// millimetres with this, and the drawing converts them back, so the two agree
/// on what a millimetre is on paper.
const double kPtPerMm = 2.834645669;

/// The drafting convention's rounded figure for the same unit: 2.835 pt to the
/// millimetre, the number pen widths are named against in a drawing schedule.
/// It is not a second measurement of a millimetre - [kPtPerMm] is the exact
/// one - it is the figure a pen weight is rounded to, so a 0.50 mm pen is the
/// 2.835 x 0.50 the DXF's line weights were written against.
const double kDraftingPtPerMm = 2.835;

// ---------------------------------------------------------------------------
// The page, in points.
//
// One place, for the same reason as the floors above: the flow's limit is
// `page - top - bottom - fixed`, so a page that is 841.89 in one writer and
// something else in another gives two limits for one sheet, and the sheet that
// fits on one branch overflows on the other. Measured, not chosen.
// ---------------------------------------------------------------------------

/// A4, portrait: 210 x 297 mm.
const double kPageWidthPt = 595.276;
const double kPageHeightPt = 841.89;

/// The margin above the title block and below the footer, in points.
const double kTopMarginPt = 32.0;
const double kBottomMarginPt = 26.0;

/// The side margin: the title block, the tables and the drawing all stop here.
const double kSideMarginPt = 38.0;

/// The height the pinned footer keeps clear at the foot of every sheet.
const double kFooterReservePt = 56.0;
