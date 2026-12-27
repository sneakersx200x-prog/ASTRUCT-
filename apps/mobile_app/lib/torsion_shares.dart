// How a storey's torsional moment reaches the columns that resist it.
//
// A lateral case used to carry one force per storey and share it equally over
// the columns of the level. That is stated and defensible for the force: the
// floor slab is a diaphragm, and a plan nobody has entered has no better
// distribution to claim. It is not defensible for torsion, because torsion is
// not equal by construction - the columns near the centre of rigidity take
// almost none of it and the corner columns take the most.
//
// The seismic module computes an accidental eccentricity of 0.05 times the plan
// length at every storey and the torsional moment that follows from it. That
// number used to stop at the seismic page: the frame received the concentric
// force only, so a column designed from the frame envelope was designed lighter
// than the code asks and nothing printed said so.
//
// The distribution is by stiffness and by distance from the centre of rigidity,
// which is what a diaphragm does:
//
//   e_i  = T * k_i * d_i / sum(k_j * d_j^2)
//
// The sum of the shares times their lever arms returns T, so the moment the
// storey carries is the moment that was applied - the property the test holds.

/// The centre of rigidity of one storey, along the axis the forces are measured
/// on: the stiffness-weighted mean position of the resisting elements.
///
/// [positionsM] and [stiffness] are the elements in the same order.
double centreOfRigidity({
  required List<double> positionsM,
  required List<double> stiffness,
}) {
  if (positionsM.length != stiffness.length) {
    throw ArgumentError(
      'positionsM has ${positionsM.length} entries and stiffness has '
      '${stiffness.length}: a position and a stiffness belong to one element',
    );
  }
  var k = 0.0;
  var kx = 0.0;
  for (var i = 0; i < stiffness.length; i++) {
    if (stiffness[i] < 0) {
      throw ArgumentError.value(stiffness[i], 'stiffness', 'is negative');
    }
    k += stiffness[i];
    kx += stiffness[i] * positionsM[i];
  }
  if (k == 0) {
    throw ArgumentError('no element has stiffness: there is no centre');
  }
  return kx / k;
}

/// The force each element takes from a torsional moment, in the same order as
/// the arguments.
///
/// The signs come out of the distances: elements on opposite sides of the
/// centre take opposite signs, which is what a diaphragm rotating does.
List<double> torsionalShares({
  required List<double> stiffness,
  required List<double> positionsM,
  required double torsionKNm,
}) {
  final centre = centreOfRigidity(
    positionsM: positionsM,
    stiffness: stiffness,
  );
  var polar = 0.0;
  for (var i = 0; i < stiffness.length; i++) {
    final d = positionsM[i] - centre;
    polar += stiffness[i] * d * d;
  }
  if (polar == 0) {
    // Every element sits on the centre of rigidity: the storey has no lever arm
    // and a torsional moment cannot be carried by it. That is a geometry the
    // caller has to answer for, not a zero to print.
    throw ArgumentError(
      'every element sits on the centre of rigidity: a torsional moment has no '
      'lever arm to resist it',
    );
  }
  return [
    for (var i = 0; i < stiffness.length; i++)
      torsionKNm * stiffness[i] * (positionsM[i] - centre) / polar,
  ];
}
