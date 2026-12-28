/// The sheet the kernel draws, handed to the layer that prints it.
///
/// One PDF path in the app: the kernel places geometry and words in paper
/// millimetres and stops there, and the report layer draws them with the fonts
/// and the Arabic shaping it already has. Two writers would drift, and the
/// sheet that ships would stop being the sheet that was checked.
///
/// The handover is [plateMarks]: one emitted sheet in, the report layer's own
/// marks and labels out.
library;

import 'dart:math' as math;

import '../../painters/sheet_ink_bearings.dart' show inkBearingsMm;
import '../../painters/sheet_marks.dart';
import '../../painters/sheet_text_widths.dart' show labelTextWidthMm;
import '../plate_kernel.dart';

/// The marks and the labels of one sheet, in paper millimetres.
({List<SheetMark> marks, List<SheetLabel> labels}) plateMarks(
  List<Prim> prims, {
  double minWidthMm = 0.13,
}) {
  final marks = <SheetMark>[];
  final labels = <SheetLabel>[];

  SheetInk inkFor(String layer) => switch (layer) {
        LayerCatalog.mainSteel || LayerCatalog.mesh || LayerCatalog.topSteel =>
          SheetInk.mesh,
        LayerCatalog.dims => SheetInk.band,
        LayerCatalog.center => SheetInk.thin,
        LayerCatalog.hidden => SheetInk.thin,
        _ => SheetInk.outline,
      };

  for (final p in prims) {
    switch (p.kind) {
      case PrimKind.line:
        for (var i = 0; i + 1 < p.pts.length; i++) {
          marks.add(SheetLine(
            p.pts[i].x,
            p.pts[i].y,
            p.pts[i + 1].x,
            p.pts[i + 1].y,
            ink: inkFor(p.layer),
          ));
        }
      case PrimKind.fill:
        // The report layer draws outlines; a filled arrowhead is small enough
        // that its edge reads as the head, and a hatch reads as its lines.
        for (var i = 0; i + 1 < p.pts.length; i++) {
          marks.add(SheetLine(
            p.pts[i].x,
            p.pts[i].y,
            p.pts[i + 1].x,
            p.pts[i + 1].y,
            ink: inkFor(p.layer),
          ));
        }
        if (p.pts.length > 2) {
          marks.add(SheetLine(
            p.pts.last.x,
            p.pts.last.y,
            p.pts.first.x,
            p.pts.first.y,
            ink: inkFor(p.layer),
          ));
        }
      case PrimKind.circle:
        final c = p.center;
        if (c != null) {
          marks.add(SheetCircle(c.x, c.y, p.radiusMm, ink: inkFor(p.layer)));
        }
      case PrimKind.arc:
        final c = p.center;
        if (c != null && p.radiusMm > 0) {
          // An arc becomes a polyline fine enough that a reader cannot see the
          // join: one segment per three degrees.
          final steps = (p.sweepDeg.abs() / 3).ceil().clamp(2, 240);
          var prevX = 0.0, prevY = 0.0;
          for (var i = 0; i <= steps; i++) {
            final a = (p.startDeg + p.sweepDeg * i / steps) *
                3.141592653589793 /
                180;
            final x = c.x + p.radiusMm * math.cos(a);
            final y = c.y + p.radiusMm * math.sin(a);
            if (i > 0) {
              marks.add(SheetLine(prevX, prevY, x, y, ink: inkFor(p.layer)));
            }
            prevX = x;
            prevY = y;
          }
        }
      case PrimKind.text:
        final at = p.at;
        final text = p.text;
        if (at == null || text == null || text.isEmpty) continue;
        // The kernel placed the word; the report layer draws it where it was
        // placed. A right-anchored word is handed over as a right-anchored
        // label: the renderer holds its right edge on the anchor itself, so
        // the engine does not also shift the box - two shifts would move the
        // word by twice its own width.
        final double width = labelTextWidthMm(text, p.heightMm);
        // The ink inside the box, so the renderer can hold the anchor on what
        // a reader sees rather than on the box: a right-anchored word is a
        // bearing short of its anchor otherwise.
        // Null when a glyph in the word was never measured: the label then
        // carries no ink rather than a zero, because zero would say its ink
        // sits exactly on the box edge.
        final ({double left, double right})? ink =
            inkBearingsMm(text, p.heightMm);
        labels.add(SheetLabel(
          text,
          x: at.x,
          y: at.y,
          sizeMm: p.heightMm,
          align: switch (p.align) {
            HAlign.center => SheetLabelAlign.centre,
            HAlign.right => SheetLabelAlign.centreRight,
            HAlign.left => SheetLabelAlign.centreLeft,
          },
          // The box is the word's measured width: the renderer needs it to
          // know how much room the word takes.
          maxWidthMm: width,
          inkLeftMm: ink?.left,
          inkRightMm: ink?.right,
        ));
    }
  }
  return (marks: marks, labels: labels);
}
