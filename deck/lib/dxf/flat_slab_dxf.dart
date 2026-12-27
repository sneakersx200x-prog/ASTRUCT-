/// The flat slab's shop drawing: the section a fixer reads, as a DXF.
///
/// Two things are different from the screen's picture, and both are because a
/// DXF is a geometric file and not a photograph of one:
///
///   * the coordinates are the true ones, in millimetres at 1:1. The screen
///     stretches the vertical axis to make a 200 mm slab readable across 6 m;
///     a CAD file that stretched an axis would carry a length nobody can
///     measure, so the section is drawn true and the reader zooms.
///   * the sentence about the two groups of top steel is written into the file
///     as TEXT. On the screen it sits under the drawing; in CAD it has to be on
///     the drawing, because the person who opens the file is the person who
///     places the bars.
///
/// The bars at the column faces and the bars at the middle of the span are on
/// their own layers as well as in their own places: a layer can be frozen, and
/// a fixer who freezes the span-middle bars must not lose the face bars with
/// them.
library;

import '../engine/design/slab/flat_slab.dart';
import '../engine/input/text/l10n.dart';
import 'dxf_document.dart';

class FlatSlabDxf {
  const FlatSlabDxf._();

  static const String outline = 'A-SLAB-OUTLINE';
  static const String mainSteel = 'A-SLAB-MAIN';
  static const String faceSteel = 'A-SLAB-TOP-FACE';
  static const String midSteel = 'A-SLAB-TOP-SPAN-MIDDLE';
  static const String dims = 'A-SLAB-DIM';
  static const String notes = 'A-SLAB-NOTES';
  static const String title = 'A-SHEET-TITLE';

  static DxfDocument document({
    required FlatSlabInput input,
    required FlatSlabResult result,
    String projectName = '',
    String member = 'Flat slab panel',
    String revision = 'A',
    double plotScale = 100,
    bool arabic = false,
  }) {
    final doc = DxfDocument(
      title: '$member - $projectName'.trim(),
      plotScale: plotScale,
    );
    doc.layer(outline, 7, lineWeightMm: 0.35);
    doc.layer(mainSteel, 1, lineWeightMm: 0.50);
    doc.layer(faceSteel, 5, lineWeightMm: 0.50);
    doc.layer(midSteel, 30, lineWeightMm: 0.50);
    doc.layer(dims, 7, lineWeightMm: 0.18);
    doc.layer(notes, 30, lineWeightMm: 0.18);
    doc.layer(title, 7, lineWeightMm: 0.25);

    final span = input.spanXM * 1000;
    final t = input.thicknessMm;
    final colW = input.columnXmm;
    if (span <= 0 || t <= 0) return doc;

    // The slab's top face is y = 0 and its soffit is y = -t: the same datum the
    // section is poured on.
    doc.rect(0, -t, span, t, layer: outline);
    for (final x in [0.0, span]) {
      doc.rect(x - colW / 2, -t - 600, colW, 600, layer: outline);
    }

    // Bottom steel, one line at the cover's depth.
    doc.line(0, -t + input.coverMm, span, -t + input.coverMm, layer: mainSteel);

    // The face bars: at each column, running into the span.
    final faceRun = span * 0.18;
    doc.line(0, -input.coverMm, faceRun, -input.coverMm, layer: faceSteel);
    doc.line(span, -input.coverMm, span - faceRun, -input.coverMm,
        layer: faceSteel);

    // The span-middle bars: their own group, at their own place. The clause
    // gives the moment and not the length, so the drawn run is the length the
    // engineer entered, and with none entered the group is drawn as a mark with
    // no length - never a made-up one.
    final len = input.midspanTopLengthMm;
    final mid = span / 2;
    if (len != null && len > 0) {
      doc.line(mid - len / 2, -input.coverMm, mid + len / 2, -input.coverMm,
          layer: midSteel);
      doc.dimension(
        a: DxfPoint(mid - len / 2, -input.coverMm),
        b: DxfPoint(mid + len / 2, -input.coverMm),
        axis: DxfDimAxis.x,
        lineAtMm: -input.coverMm - 180,
        layer: dims,
        textHeightMm: 90,
        arrowMm: 40,
      );
    } else {
      // A mark, not a length: two ticks either side of the centre with the
      // sentence that says why there is no dimension.
      for (final dx in [-60.0, 60.0]) {
        doc.line(mid + dx, -input.coverMm, mid + dx, -input.coverMm - 120,
            layer: midSteel);
      }
    }

    // The dimension of the span, above the slab.
    doc.dimension(
      a: DxfPoint(0, 0),
      b: DxfPoint(span, 0),
      axis: DxfDimAxis.x,
      lineAtMm: 420,
      layer: dims,
      textHeightMm: 120,
      arrowMm: 50,
    );

    String L(String key) => arabic ? arOf(key) : key;

    // ---- the words on the drawing -----------------------------------------
    doc.text(
      L('the bars at the column face and the bars at the middle of the span '
          'are two groups - not one continuous bar'),
      x: 0,
      y: -t - 900,
      heightMm: 110,
      layer: notes,
    );
    doc.text(
      L('6-5: at the face'),
      x: 0,
      y: 140,
      heightMm: 90,
      layer: notes,
    );
    doc.text(
      L('6-19: at mid-span'),
      x: mid - 400,
      y: 140,
      heightMm: 90,
      layer: notes,
    );
    doc.text(
      len == null
          ? L('span-middle top bars: length - (the clause gives the moment, '
              'not the length)')
          : '${L('span-middle top bars')}: ${len.toStringAsFixed(0)} mm '
              '(${L('entered by the engineer, not computed by the clause')})',
      x: 0,
      y: -t - 1080,
      heightMm: 110,
      layer: notes,
    );
    doc.text(
      '${member}  -  ${L('section at 1:1, true coordinates')}',
      x: 0,
      y: -t - 1300,
      heightMm: 130,
      layer: title,
    );
    doc.text(
      'rev $revision',
      x: span - 300,
      y: -t - 1300,
      heightMm: 110,
      layer: title,
    );
    return doc;
  }
}
