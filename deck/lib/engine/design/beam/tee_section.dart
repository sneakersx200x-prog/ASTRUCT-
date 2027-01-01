// The section a beam actually is, at the face the moment puts in tension.
//
// A T beam is not one section. Sagging puts the flange in compression and the
// whole T carries: I_g includes the flange and y_t is measured from the bottom
// face. Hogging puts the flange in tension, the slab over the support cracks,
// and only the web carries: I_g is the web's rectangle and y_t is measured from
// the top face. One number for both faces is right at one of them and wrong at
// the other, and the row that printed it would not say which.
//
// The parameter is the physical fact and not the shape of the moment: a caller
// says whether the flange is in compression, and the function decides nothing
// about which face that leaves in tension.
//
// y_t is measured from the tensioned face, because that is the distance
// M_cr = f_ct * I_g / y_t is measured to. y_bar is measured from the top face
// and is returned as well, so a sheet can print the centroid without working it
// out a second time and getting a second answer.
library;

/// One section's centroid and second moment, from its web, its flange and the
/// slab over it.
///
/// [bfMm] is the width the design uses - min(b_e of cl 6-3-1-8, the entered
/// flange width) - not the full slab the beam sits in: a flange wider than the
/// clause allows carries steel it does not have, and I_g comes out larger than
/// the section's, which makes the deflection smaller than it is.
///
/// A web that is not wider than the flange, or a flange thickness that is zero
/// or the whole depth, is a rectangle: the section falls back to the web alone
/// and says so through [yBarMm] = h/2, which is the same number from both faces.
({double ytMm, double igMm4, double yBarMm}) teeSection({
  required double bwMm,
  required double hMm,
  required double bfMm,
  required double hfMm,
  required bool flangeInCompression,
}) {
  final bool flanged = flangeInCompression &&
      bfMm > bwMm &&
      hfMm > 0 &&
      hfMm < hMm;
  if (!flanged) {
    final double ig = bwMm * hMm * hMm * hMm / 12;
    // The web alone is symmetric, so the centroid is at mid-depth and y_t is
    // the same from either face.
    return (ytMm: hMm / 2, igMm4: ig, yBarMm: hMm / 2);
  }
  final double af = bfMm * hfMm;
  final double yf = hfMm / 2;
  final double aw = bwMm * (hMm - hfMm);
  final double yw = hfMm + (hMm - hfMm) / 2;
  final double a = af + aw;
  final double yBar = (af * yf + aw * yw) / a;
  final double iF = bfMm * hfMm * hfMm * hfMm / 12;
  final double iW = bwMm * (hMm - hfMm) * (hMm - hfMm) * (hMm - hfMm) / 12;
  final double df = yBar - yf;
  final double dw = yw - yBar;
  final double ig = iF + af * df * df + iW + aw * dw * dw;
  // The flange is in compression, so the tensioned face is the bottom one and
  // y_t runs from it up to the centroid.
  return (ytMm: hMm - yBar, igMm4: ig, yBarMm: yBar);
}
