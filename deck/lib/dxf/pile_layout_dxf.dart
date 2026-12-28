import 'dart:math' as math;

import '../engine/design/foundation/pile_cap_engine.dart';
import 'dxf_document.dart';
import 'sheet_frame.dart' show SheetLanguage;

// The pile layout: every pile of a cap where the design puts it, at its own
// diameter, with the cap's outline round them and the least centre distance
// printed.
//
// The positions are the design's - `PileCapDesign.pileX/pileY`, from the layout
// the engine chose for the count it was given - and not a grid this drawing
// invents. A pile set out from a drawing that guessed its position is a pile in
// the wrong place, and the pile is poured first.
class PileLayoutDxf {
  const PileLayoutDxf({
    required this.design,
    required this.name,
    this.projectName = '',
    this.foundingLevelMm,
    this.language = SheetLanguage.english,
    this.date,
  });

  final PileCapDesign design;

  /// The cap's own mark: the pile layout of PC1 is PC1's.
  final String name;

  final String projectName;

  /// The level the piles are cut at, from the footing design. Null when the
  /// project does not hold it, and then the sheet prints no level rather than
  /// a plausible one.
  final double? foundingLevelMm;

  final SheetLanguage language;
  final DateTime? date;

  static const String layerOutline = 'A-PILE-OUTLINE';
  static const String layerPiles = 'A-PILE-PILES';
  static const String layerDims = 'A-PILE-DIM';
  static const String layerText = 'A-PILE-NOTES';

  double get capLengthMm => design.i.lengthMm;
  double get capWidthMm => design.i.widthMm;
  double get pileDiameterMm => design.i.pileDiameterMm;

  int get pileCount => design.pileX.length;

  /// The least centre-to-centre distance between two piles, mm. Null with one
  /// pile: a distance needs two.
  double? get leastSpacingMm {
    final List<double> xs = design.pileX;
    final List<double> ys = design.pileY;
    double? least;
    for (int a = 0; a < xs.length; a++) {
      for (int b = a + 1; b < xs.length; b++) {
        final double dx = xs[a] - xs[b];
        final double dy = ys[a] - ys[b];
        final double d = math.sqrt(dx * dx + dy * dy);
        if (least == null || d < least) least = d;
      }
    }
    return least;
  }

  DxfDocument build({bool sheet = true}) {
    final DxfDocument doc = DxfDocument(
      title: 'PILE LAYOUT $name',
      paperWidthMm: 420,
      paperHeightMm: 297,
    );
    doc.layer(layerOutline, 7, lineWeightMm: 0.35);
    doc.layer(layerPiles, 1, lineWeightMm: 0.25);
    doc.layer(layerDims, 7, lineWeightMm: 0.13);
    doc.layer(layerText, 7, lineWeightMm: 0.18);

    final double textH = math.max(80, capLengthMm / 60);
    doc.rect(0, 0, capLengthMm, capWidthMm, layer: layerOutline);
    final double r = pileDiameterMm / 2;
    for (int k = 0; k < pileCount; k++) {
      final double x = design.pileX[k];
      final double y = design.pileY[k];
      doc.circle(x, y, r, layer: layerPiles);
      doc.text(
        'P${k + 1}',
        x: x + r + textH * 0.3,
        y: y + r + textH * 0.3,
        heightMm: textH * 0.8,
        layer: layerText,
      );
    }

    doc.dimension(
      a: DxfPoint(0, 0),
      b: DxfPoint(capLengthMm, 0),
      axis: DxfDimAxis.x,
      lineAtMm: -textH * 3,
      layer: layerDims,
      textHeightMm: textH,
    );
    doc.dimension(
      a: DxfPoint(0, 0),
      b: DxfPoint(0, capWidthMm),
      axis: DxfDimAxis.y,
      lineAtMm: -textH * 3,
      layer: layerDims,
      textHeightMm: textH,
    );

    final double? least = leastSpacingMm;
    doc.text(
      '$pileCount piles dia ${pileDiameterMm.round()} mm'
      '${least == null ? '' : '  least centres ${least.round()} mm'}',
      x: 0,
      y: capWidthMm + textH * 2.2,
      heightMm: textH,
      layer: layerText,
    );
    doc.text(
      'CAP ${capLengthMm.round()} x ${capWidthMm.round()} mm'
      '${foundingLevelMm == null ? '' : '  founding level ${foundingLevelMm!.toStringAsFixed(2)} m'}',
      x: 0,
      y: capWidthMm + textH * 1.2,
      heightMm: textH,
      layer: layerText,
    );
    return doc;
  }
}
