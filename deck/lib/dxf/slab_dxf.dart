import 'dart:math' as math;

import '../engine/design/slab/slab_engine.dart';
import '../engine/input/project/project.dart';
import 'dxf_document.dart';

/// The slab's shop drawing, as a DXF a draughtsman opens.
///
/// The drawing is authored in millimetres at 1:1, which is what a DXF is: the
/// sheet's plot scale is the document's, so the file opens at the size it was
/// drawn. Every entity sits on a named layer with the colour the printed set
/// uses, so a change of colour in the CAD file is a change of meaning and not a
/// change of taste.
///
/// The numbers on it are the engine's: the thickness and cover the panel was
/// designed with, the bar diameter, and the spacing the steel area works out to.
/// A drawing that shows a shape with no numbers is not a shop drawing.
class SlabDxf {
  const SlabDxf._();

  static const String outline = 'A-SLAB-OUTLINE';
  static const String mainSteel = 'A-SLAB-MAIN';
  static const String topSteel = 'A-SLAB-TOP';
  static const String dims = 'A-SLAB-DIM';
  static const String notes = 'A-SLAB-NOTES';
  static const String title = 'A-SHEET-TITLE';

  /// The longest run of panel the detail shows, in millimetres.
  static const double stripMm = 1500;

  /// The bar spacing the required steel works out to at the entered diameter,
  /// rounded down to a whole 10 mm the way a fixer sets it.
  static double spacingFor(SlabInputs inputs, double asMm2PerM) {
    // A spacing is an instruction to a steel fixer. Zero is what an
    // infinite area used to turn into; in debug that is a crash, not a
    // number, and in release the guard above this keeps it away.
    assert(asMm2PerM.isFinite, 'spacing from a non-finite area');
    if (asMm2PerM <= 0) return 0;
    final a = math.pi * inputs.barDiameter * inputs.barDiameter / 4;
    return (1000 * a / asMm2PerM / 10).floorToDouble() * 10;
  }

  static DxfDocument document({
    required Project project,
    required SlabInputs inputs,
    required PanelResult panel,
    String member = 'Solid slab panel',
    String revision = 'A',
    double plotScale = 10,
  }) {
    final doc = DxfDocument(
      title: '$member — ${project.name}',
      paperWidthMm: 420,
      paperHeightMm: 297,
      plotScale: plotScale,
    );
    // The colours are the printed set's: outline and dimensions black, main
    // steel red, top steel red on its own layer so it can be frozen, notes
    // orange. Line weights follow the same order as the printed sheet.
    doc.layer(outline, 7, lineWeightMm: 0.25);
    doc.layer(mainSteel, 1, lineWeightMm: 0.50);
    doc.layer(topSteel, 1, lineWeightMm: 0.50);
    doc.layer(dims, 7, lineWeightMm: 0.18);
    doc.layer(notes, 30, lineWeightMm: 0.18);
    doc.layer(title, 7, lineWeightMm: 0.25);

    // A shop drawing is instructions to a steel fixer. An area that came out
    // infinite is not a number to draw at a spacing derived from it - the old
    // path turned it into "at 0 mm", which is a bar every zero millimetres.
    // Nothing is drawn, and the sheet says why.
    if (!panel.steelFinite) {
      doc.text(
        'NOT DRAWN: the steel area is not computable. The moment on this '
        'panel is past what the section carries, so there is no spacing to '
        'draw. Design the section first.',
        x: 20,
        y: 260,
        heightMm: 4,
        layer: notes,
      );
      return doc;
    }

    final spanMm = panel.spanM * 1000;
    final length = spanMm > 0 && spanMm < stripMm ? spanMm : stripMm;
    final t = inputs.thickness;
    final cover = inputs.cover;
    final bar = inputs.barDiameter;
    final sPos = spacingFor(inputs, panel.asPos);
    final sNeg = spacingFor(inputs, panel.asNeg);

    // The section: a band of the panel, open at both ends, with a break at each
    // end so it reads as a detail and not as the whole panel.
    const x0 = 0.0;
    final x1 = x0 + length;
    const y0 = 0.0;
    final y1 = y0 + t;
    doc
      ..line(x0, y0, x1, y0, layer: outline)
      ..line(x0, y1, x1, y1, layer: outline);
    for (final x in [x0, x1]) {
      final dir = x == x0 ? 1.0 : -1.0;
      doc.polyline(
        [
          DxfPoint(x, y0),
          DxfPoint(x + 40 * dir, y0 - 30),
          DxfPoint(x + 40 * dir, y1 + 30),
          DxfPoint(x, y1),
        ],
        layer: outline,
        closed: false,
      );
    }

    // The bars, at the spacing the steel works out to, each at its cover.
    final yb = y0 + cover + bar / 2;
    final yt = y1 - cover - bar / 2;
    final nBottom = _barCount(length, sPos);
    for (var i = 0; i < nBottom; i++) {
      final x = x0 + (i + 0.5) * (length / nBottom);
      doc.circle(x, yb, bar / 2, layer: mainSteel);
    }
    if (panel.asNeg > 0) {
      final nTop = _barCount(length, sNeg);
      for (var i = 0; i < nTop; i++) {
        final x = x0 + (i + 0.5) * (length / nTop);
        doc.circle(x, yt, bar / 2, layer: topSteel);
      }
    }

    // The dimensions: the thickness on the section, the strip's length under
    // it. A shop drawing is measured, not scaled off the paper.
    doc
      ..dimension(
        a: DxfPoint(x1, y0),
        b: DxfPoint(x1, y1),
        axis: DxfDimAxis.y,
        lineAtMm: x1 + 160,
        layer: dims,
        textHeightMm: 70,
        arrowMm: 30,
      )
      ..dimension(
        a: DxfPoint(x0, y0),
        b: DxfPoint(x1, y0),
        axis: DxfDimAxis.x,
        lineAtMm: y0 - 240,
        layer: dims,
        textHeightMm: 70,
        arrowMm: 30,
      );

    // The notes: what the drawing is, what the bars are, what the cover is.
    // The bar marks sit above the section, not inside it: a note written over
    // the concrete is a note nobody can read, and the two marks printed on top
    // of each other.
    final t1 = inputs.thickness.toStringAsFixed(0);
    final t2 = inputs.fcu.toStringAsFixed(0);
    final t3 = inputs.fy.toStringAsFixed(0);
    doc
      ..text(
        '$member — ${project.name}',
        x: x0,
        y: y1 + 460,
        heightMm: 90,
        layer: title,
      )
      ..text(
        'ECP 203-2025 · t = $t1 mm · fcu $t2 MPa · fy $t3 MPa',
        x: x0,
        y: y1 + 330,
        heightMm: 55,
        layer: title,
      )
      ..text(
        'BOTTOM Ø${bar.toStringAsFixed(0)} @ ${sPos.toStringAsFixed(0)} c/c',
        x: x0 + 20,
        y: y1 + 200,
        heightMm: 60,
        layer: notes,
      )
      ..text(
        panel.asNeg > 0
            ? 'TOP Ø${bar.toStringAsFixed(0)} @ ${sNeg.toStringAsFixed(0)} c/c'
            : 'TOP: none required',
        x: x0 + 20,
        y: y1 + 110,
        heightMm: 60,
        layer: notes,
      )
      ..text(
        'COVER ${cover.toStringAsFixed(0)} mm · As+ ${panel.asPos.toStringAsFixed(0)} '
        'mm2/m · As- ${panel.asNeg.toStringAsFixed(0)} mm2/m',
        x: x0,
        y: y0 - 380,
        heightMm: 55,
        layer: notes,
      )
      ..text(
        'DETAIL: ${length.toStringAsFixed(0)} mm of '
        '${spanMm.toStringAsFixed(0)} mm shown · scale 1:'
        '${plotScale.toStringAsFixed(0)} · dimensions in mm',
        x: x0,
        y: y0 - 500,
        heightMm: 50,
        layer: notes,
      );
    return doc;
  }

  /// How many bars fit along [length] at [spacing], and at least two: a
  /// section that shows one bar is a section that says nothing about spacing.
  static int _barCount(double length, double spacing) {
    if (spacing <= 0) return 2;
    final n = (length / spacing).ceil() + 1;
    return n < 2 ? 2 : n;
  }
}
