// The clear height: the storey height less the deepest beam that meets the
// joint. One rule, and it serves both the column and the wall - a column
// shortened by one number and a wall standing in a height worked out from
// another is the same building measured twice.
//
// The column engine carries `beamMaxDepthMm = 700`, one number for the whole
// building, and every column is shortened by it. A column with no deep beam
// near it therefore takes a clear height it does not have, and the wall on the
// same line inherits the same number twice: once as a clear height that is too
// short and once as a line load that is too light.
//
// The frame's own answer is a depth per joint (`beamDepthByJoint`, which
// returns the greater of the two lines meeting at a joint, in mm). This file
// holds the rule for reading it, and the rule is the part that matters:
//
//   a joint that is **not in the map** has no design, and that is not a zero.
//
// A zero would leave the clear height at the full storey - the wall would weigh
// more than it does - and the building-wide 700 would cut it short. Neither is
// a reading of the frame. A joint the frame did not solve has an unknown clear
// height here, carried as null with the key that says why, and it is up to the
// caller to refuse the wall load rather than to invent one.

/// Why a clear height could not be read.
///
/// One vocabulary for the frame, the column and the wall: the frame names a
/// joint it did not analyse `unanalysed`, and this file uses the same word
/// rather than a second name for the same state.
enum ClearHeightMissing {
  /// The frame produced no map at all: nothing has been analysed yet.
  frameNotAnalysed,

  /// The frame analysed other joints, but not this one. Not a zero-depth beam:
  /// the joint has no design, so the height under it is unknown.
  unanalysed,

  /// The beam is as deep as the storey or deeper: the geometry is wrong
  /// somewhere, and a negative clear height is not a wall.
  beamDeeperThanStorey,
}

/// The clear height, with the arithmetic that produced it or the key that says
/// what is missing.
class WallClearHeight {
  const WallClearHeight({
    required this.metres,
    this.missing = const <ClearHeightMissing>[],
    this.working = '',
  });

  /// The clear height in metres, or null when it is not known.
  final double? metres;

  /// The reason it is not known, as keys: the screen translates them.
  final List<ClearHeightMissing> missing;

  /// The arithmetic, so a reader can check it.
  final String working;

  bool get known => metres != null;
}

/// The clear height under the deepest beam meeting [jointCode].
///
/// This is the one rule for the column and the wall: the column engine and the
/// wall load both read their height here rather than each carrying its own.
///
/// [depthMmByJoint] is the frame's answer: a joint code (`C1`, `C2`) to the
/// depth of the deepest beam meeting it, in mm. Pass it straight from
/// `beamDepthByJoint`; do not substitute a building-wide number for a joint
/// that is missing from it.
WallClearHeight wallClearHeightAtJoint({
  required double storeyHeightM,
  required String jointCode,
  required Map<String, double>? depthMmByJoint,
}) {
  if (depthMmByJoint == null) {
    return const WallClearHeight(
      metres: null,
      missing: <ClearHeightMissing>[ClearHeightMissing.frameNotAnalysed],
    );
  }
  if (!depthMmByJoint.containsKey(jointCode)) {
    return const WallClearHeight(
      metres: null,
      missing: <ClearHeightMissing>[ClearHeightMissing.unanalysed],
    );
  }
  final double depthMm = depthMmByJoint[jointCode]!;
  if (!(storeyHeightM > 0) || depthMm < 0 || depthMm >= storeyHeightM * 1000) {
    return WallClearHeight(
      metres: null,
      missing: const <ClearHeightMissing>[ClearHeightMissing.beamDeeperThanStorey],
      working: 'storey ${storeyHeightM.toStringAsFixed(2)} m, '
          'beam ${depthMm.toStringAsFixed(0)} mm',
    );
  }
  final double clear = storeyHeightM - depthMm / 1000;
  return WallClearHeight(
    metres: clear,
    working: '${storeyHeightM.toStringAsFixed(2)} m storey - '
        '${depthMm.toStringAsFixed(0)} mm beam = '
        '${clear.toStringAsFixed(2)} m clear',
  );
}
