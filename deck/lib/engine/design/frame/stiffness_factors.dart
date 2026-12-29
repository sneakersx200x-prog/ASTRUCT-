// The effective stiffness a frame analysis is run with.
//
// ECP 2025, cl. 6-1(ي), p.6-1 and 6-2: an analysis by finite elements, by any
// numerical method, or by the theory of elasticity takes the effect of cracking
// through effective second moments of area. The clause prints two sets:
//
//   member        uncracked     cracked
//   column          0.7 I_g      0.5 I_g
//   shear wall      0.7          0.35
//   beam              -          0.5
//   flat slab         -          0.25
//
// A beam and a flat slab have one number each in the clause, so they have one
// here: a second value would be a number nobody stated.
//
// Before this file the engine had no factor at all - both frames were solved on
// the gross section - and the one stiffness factor it did have was the walls'
// 0.5, an assumption written into the code with a comment saying so. That put a
// cracked wall and an uncracked column in the same comparison, and the wall
// carries almost the whole storey force.
import 'dart:math' as math;

/// One concrete grade's secant modulus, in kN/m2.
///
/// E = 4700 sqrt(f_cu), MPa, converted to kN/m2. One derivation, because two
/// callers had their own: the space frame computed this and the plane frame
/// carried `30000.0` - which is 30 MPa, some 850 times under the real modulus,
/// and a number that happened to cancel out only because every member of that
/// frame was given the same one.
double concreteModulusKNm2(double fcuMpa) =>
    4700 * math.sqrt(fcuMpa) * 1000;

/// The clause's two sets, as the pair a frame is solved with.
class StiffnessFactors {
  const StiffnessFactors({required this.column, required this.wall});

  /// cl. 6-1(ي): what an analysis takes when it takes cracking into account.
  ///
  /// The default, because the clause asks for cracking and a building being
  /// designed is cracked under service load. The uncracked set is the
  /// exception, and a caller that wants it has a reason to state.
  static const StiffnessFactors cracked =
      StiffnessFactors(column: 0.5, wall: 0.35);

  /// The clause's other column: 0.7 for a column and 0.7 for a wall.
  static const StiffnessFactors uncracked =
      StiffnessFactors(column: 0.7, wall: 0.7);

  /// What a column's second moment is multiplied by.
  final double column;

  /// What a shear wall's stiffness is multiplied by.
  final double wall;

  /// cl. 6-1(ي): 0.5, one number for a beam, cracked or not. A constant and not
  /// a field: the clause prints no second value, so a field would invite one.
  static const double beam = 0.5;

  /// A flat slab is 0.25 in the clause and is deliberately not a field here: no
  /// member of either frame this engine solves is a flat slab. The frames are
  /// columns and beams, and a wall enters as a stiffness, not as a member. A
  /// factor with no member to multiply would be a number nothing reads.

  /// Stable in a cache key. Two analyses that differ only here are two
  /// analyses, and a key that left this out would hand one the other's frame.
  String get key => 'c$column|w$wall';
}
