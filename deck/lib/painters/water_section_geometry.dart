import 'dart:math' as math;

/// The numbers the water section's drawing stands on, kept out of the painter.
///
/// A canvas cannot be read back, so the drawing is split: this is what the
/// section is and what the stresses come to, and the painter only puts it on
/// paper. Every field here is a number the engine computed - the painter adds
/// no arithmetic of its own, which is what keeps the picture and the card from
/// disagreeing.
///
/// The drawing is a section, not an elevation: b is the strip's width and t the
/// wall's thickness, and the stress diagram beside it is drawn across t.
class WaterSectionGeometry {
  const WaterSectionGeometry({
    required this.bMm,
    required this.tMm,
    required this.axialStress,
    required this.bendingStress,
    required this.limitStress,
    required this.rhoMinPercent,
    required this.coverMm,
  });

  /// The strip's width, mm.
  final double bMm;

  /// The wall's thickness, mm.
  final double tMm;

  /// f_ct(N), N/mm2: uniform over the section.
  final double axialStress;

  /// f_ct(M), N/mm2: the bending stress at the tension face.
  final double bendingStress;

  /// f_ctr / (eta1 eta), N/mm2 - the limit of Eq [4-88].
  final double limitStress;

  /// The minimum steel of 4-3-2-7 item هـ, per cent, per face and direction.
  final double rhoMinPercent;

  /// The cover of table (4-13) p.4-72, in mm, from the walls and solid slabs
  /// column. It is drawn to scale and dimensioned: a cover that is drawn and
  /// not written is a cover the reader measures off the page.
  final double coverMm;

  /// The stress at the tension face: the two added, Eq [4-88].
  double get tensionFiber => axialStress + bendingStress;

  /// The stress at the opposite face. The axial part is compression there and
  /// the bending part is too, so this is the smaller of the two ends and it is
  /// drawn so the diagram closes on both faces.
  double get otherFiber => axialStress - bendingStress;

  /// How much of the limit the demand uses: 1.0 is exactly at it.
  double get limitRatio => limitStress <= 0 ? 0 : tensionFiber / limitStress;

  /// As_min for the strip: rho_min per cent of b x t, in mm2, per face and
  /// direction. The clause states the ratio and the engineer turns it into
  /// bars; this is the area that ratio means on this section, and the drawing
  /// prints it so the conversion starts from a number.
  double get minSteelAreaMm2 => rhoMinPercent / 100 * bMm * tMm;

  /// The largest absolute stress the diagram has to hold, so both ends of the
  /// section and the limit line fit on one scale.
  double get scaleMax =>
      math.max(limitStress.abs(), math.max(tensionFiber.abs(), otherFiber.abs()));

  /// True when the section is drawn as wide as it is thick rather than as a
  /// thin strip: b of 1000 against t of 850 is nearly square, and a drawing
  /// that always drew a wide slab would be drawing a different wall.
  bool get isNearlySquare => (bMm / (tMm <= 0 ? 1 : tMm)) < 1.6;
}
