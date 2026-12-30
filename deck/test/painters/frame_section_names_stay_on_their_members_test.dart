// A section's name is on its own member.
//
// The name is written beside the member - above a beam, up a column - so it is
// never inside the member's own box. What it must be is attached to it: within
// a label's height of the member it names, and never out on the edge of the
// sheet. A name that escapes its member reads as the next member's, and three
// names stacked on the left margin read as nothing at all.
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/frame/portal_frame_engine.dart';
import 'package:astruct/engine/design/seismic/seismic_engine.dart'
    show DuctilityLevel;
import 'package:astruct/painters/frame_section_painter.dart';
import 'package:astruct/theme/tokens.dart';

const PortalFrameInput _portal = PortalFrameInput(
  columnBarMm: 16,
  fcu: 30,
  fy: 420,
  spanM: 6,
  heightM: 4,
  beamWidthMm: 250,
  beamDepthMm: 600,
  columnWidthMm: 300,
  columnDepthMm: 500,
  coverMm: 50,
  deadKNm: 20,
  liveKNm: 10,
  columnFaceBars: 2,
  columnSideBars: 1,
  topBarMm: 16,
  bottomBarMm: 16,
  stirrupMm: 8,
  ductility: DuctilityLevel.adequate,
  columnStirrupSpacingMm: 100,
  beamAxisOffsetMm: 0,
);

FrameSectionPainter _paint(Size size) {
  final PortalAnalysis a = analysePortalFrame(_portal);
  final List<(double, double)> sections = <(double, double)>[
    for (int k = 0; k < a.frame.members.length; k++)
      (a.frame.nodes[a.frame.members[k].j].y -
                  a.frame.nodes[a.frame.members[k].i].y)
              .abs() >
              (a.frame.nodes[a.frame.members[k].j].x -
                      a.frame.nodes[a.frame.members[k].i].x)
                  .abs()
          ? (0.30, 0.50)
          : (0.25, 0.60),
  ];
  final FrameSectionPainter p = FrameSectionPainter(
    t: AppTokens.light,
    frame: a.frame,
    sections: sections,
    labelStyle: const TextStyle(fontSize: 9.5),
    envelope: a.envelope,
  );
  p.paint(Canvas(ui.PictureRecorder()), size);
  return p;
}

void main() {
  for (final Size size in <Size>[Size(411, 300), Size(320, 260)]) {
    test('every section name is on its own member, at $size', () {
      final FrameSectionPainter p = _paint(size);
      expect(p.memberBoxes.length, 3, reason: 'two columns and one beam');

      final List<FrameLabelBox> named =
          p.labels.where((FrameLabelBox l) => l.owner != null).toList();
      expect(named, isNotEmpty);

      for (final FrameLabelBox l in named) {
        final Rect member = p.memberBoxes[l.owner!];
        // A name is written beside its member: within its own height of it.
        final Rect near = member.inflate(l.placed.height + 6);
        expect(near.contains(l.placed.center), isTrue,
            reason: '"${l.text}" for member ${l.owner} sits at '
                '${l.placed.center} and its member is $member');
      }

      final Map<int, int> count = <int, int>{};
      for (final FrameLabelBox l in named) {
        count[l.owner!] = (count[l.owner!] ?? 0) + 1;
      }
      for (final int k in count.keys) {
        expect(count[k], 1, reason: 'member $k carries ${count[k]} names');
      }

      // A portal has two column lines and one beam, each named once.
      var columnLines = 0, beams = 0;
      for (final FrameLabelBox l in named) {
        if (l.text == '300×500') columnLines++;
        if (l.text == '250×600') beams++;
      }
      expect(columnLines, 2, reason: 'two column lines, $columnLines named');
      expect(beams, 1, reason: 'one beam, $beams named');
    });
  }
}
