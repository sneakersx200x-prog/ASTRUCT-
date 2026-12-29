// The joint is designed twice in this tree: once in `joint_design.dart`, which
// names what governs it, and once inside the portal frame's own `_designJoint`.
// The portal's copy is the one that runs on a real frame, so this test is the
// number that says whether the two agree - it prints the differences and holds
// them to zero, rather than asserting a memory of them.
//
//   flutter test test/engine/joint_two_implementations_test.dart
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/frame/joint_design.dart';
import 'package:astruct/engine/design/frame/joint_shear.dart';
import 'package:astruct/engine/design/frame/portal_frame_engine.dart';

void main() {
  test('the two joint designs give the same numbers on the same joint', () {
    const PortalFrameInput input = PortalFrameInput(fcu: 30, fy: 400);
    final PortalFrameDesign frame = designPortalFrame(input);
    final PortalJointDesign pj = frame.joint;

    final JointDesign jd = designJoint(
      beamWidthMm: input.beamWidthMm,
      beamDepthMm: input.beamDepthMm,
      columnWidthMm: input.columnWidthMm,
      columnDepthMm: input.columnDepthMm,
      fcuMPa: input.fcu,
      fyMPa: input.fy,
      phiBeamMm: input.topBarMm,
      phiTieMm: input.stirrupMm,
      // The demand the portal's own joint arrived at, so the two are comparing
      // the same question and not two different ones.
      qjuKN: pj.qUjhKN,
      // The depth the beam's bar has to develop in. This one number is the
      // test's own and not the engine's: it is named here so nobody reads it as
      // the portal's.
      ldhAvailableMm: input.columnDepthMm - input.coverMm,
      position: input.columnContinuous
          ? JointColumnPosition.continuous
          : JointColumnPosition.terminating,
      confinement: switch (input.confinement) {
        PortalConfinement.fourFaces => JointConfinement.fourFaces,
        PortalConfinement.threeFaces => JointConfinement.threeFaces,
        PortalConfinement.other => JointConfinement.other,
      },
      type: input.jointType == PortalJointType.type1
          ? JointType.type1
          : JointType.type2,
    );

    final String diff = <String>[
      'kj       portal ${pj.kj.toStringAsFixed(4)}  joint '
          '${jd.kj.toStringAsFixed(4)}  delta '
          '${(pj.kj - jd.kj).abs().toStringAsFixed(4)}',
      'A_j      portal ${pj.ajMm2.toStringAsFixed(1)}  joint '
          '${jd.ajMm2.toStringAsFixed(1)}  delta '
          '${(pj.ajMm2 - jd.ajMm2).abs().toStringAsFixed(1)} mm2',
      'Q_u_max  portal ${pj.qUjmaxKN.toStringAsFixed(1)}  joint '
          '${jd.capacityKN.toStringAsFixed(1)}  delta '
          '${(pj.qUjmaxKN - jd.capacityKN).abs().toStringAsFixed(1)} kN',
      'Q_u_jh   portal ${pj.qUjhKN.toStringAsFixed(1)}  joint '
          '${jd.qjuKN.toStringAsFixed(1)}',
    ].join('\n');
    // ignore: avoid_print
    print(diff);

    expect(pj.kj, closeTo(jd.kj, 1e-9), reason: diff);
    expect(pj.ajMm2, closeTo(jd.ajMm2, 1e-6), reason: diff);
    expect(pj.qUjmaxKN, closeTo(jd.capacityKN, 1e-6), reason: diff);
  });
}
