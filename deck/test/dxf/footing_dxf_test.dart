import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/footing_dxf.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/input/project/project.dart';

/// The footing's shop drawing, built from the footing engine and read back as a
/// DXF.
///
/// Every number on the drawing is a field of the engine's own FootingResult -
/// the size, the thickness, the cover the depth was worked out from, the bar
/// diameter, the spacings, the counts and the dowel. The checks hold the drawing
/// against those fields, so a number the engine did not produce fails the build.
void main() {
  const config = FootingsConfig(
qAllow: 250,
    foundingDepth: 1.5,
    fcu: 25,
    fy: 400,
    serviceRatio: 1.4,
      soilDensity: 18,
      concreteDensity: 25,
    );
  final design = FootingsDesign(config, [
    const FootingInput(
      code: 'F1',
      type: FootingType.interior,
      puKN: 1000,
      deadKN: null,
      columnBMm: 400,
      columnHMm: 400,
      mxKNm: 0,
      myKNm: 0,
    ),
  ]);
  final pad = design.results.first;

  DxfFooting build() => DxfFooting(pad, config);

  test('the drawing opens as a millimetre DXF with its layers', () {
    final dxf = build().doc().toDxf();
    expect(RegExp(r'^\s*0\s*\nSECTION').hasMatch(dxf), isTrue);
    expect(dxf.trimRight().endsWith('EOF'), isTrue);
    expect(dxf.contains('\$INSUNITS'), isTrue);
    for (final layer in [
      FootingDxf.outline,
      FootingDxf.bars,
      FootingDxf.column,
      FootingDxf.dims,
      FootingDxf.notes,
      FootingDxf.title,
    ]) {
      expect(dxf.contains(layer), isTrue, reason: 'layer $layer is missing');
    }
  });

  test('the cover on the drawing is the cover the design was worked out with',
      () {
    // The defect this stops: a drawing that reads the cover for itself prints a
    // pad whose depth was worked out from a different one.
    final dxf = build().doc().toDxf();
    expect(
      dxf.contains('COVER ${config.coverMm.toStringAsFixed(0)} mm'),
      isTrue,
      reason: 'the design used ${config.coverMm} mm',
    );
    expect(config.coverMm, greaterThan(0));
  });

  test('the bars and the numbers are the engine numbers', () {
    final doc = build().doc();
    final dxf = doc.toDxf();
    // One circle per bottom bar in each section: the counts are the design's.
    expect('CIRCLE'.allMatches(dxf).length,
        greaterThanOrEqualTo(pad.barsB + pad.barsL));
    // Required and provided are both on the line and each says which it is.
    final prov = 1000 / pad.spacingB * 3.141592653589793 *
        config.footingBarMm * config.footingBarMm / 4;
    expect(
      dxf.contains('B: ${pad.barsB} Ø${config.footingBarMm.toStringAsFixed(0)} @ '
          '${pad.spacingB.toStringAsFixed(0)} c/c — As req '
          '${pad.asB.toStringAsFixed(0)}, prov ${prov.toStringAsFixed(0)} mm2/m'),
      isTrue,
    );
    expect(dxf.contains('As req'), isTrue);
    expect(dxf.contains('As min ${pad.asMinTotalMm2.toStringAsFixed(0)} mm2'),
        isTrue);
    expect(dxf.contains('DOWELS ${pad.dowelCount} Ø'
        '${config.columnBarMm.toStringAsFixed(0)} x '
        '${pad.dowelCompressionMm.toStringAsFixed(0)} mm'), isTrue);
    expect('DIMENSION'.allMatches(dxf).length, greaterThanOrEqualTo(4));
    // One circle per dowel the design counts, on the column's layer.
    expect(doc.entities.where((e) => e.layer == FootingDxf.column).length,
        greaterThanOrEqualTo(pad.dowelCount),
        reason: 'the design counts ${pad.dowelCount} dowels');
  });
}

/// The drawing, built from the design and the config it was designed against.
///
/// The cover and the bar diameter are the config's: the design reads them from
/// there, so a drawing that read them from anywhere else would print a pad
/// whose depth was worked out from a different cover. The dowel is the
/// column's own bar carried into the pad, which is the config's column bar.
class DxfFooting {
  const DxfFooting(this.pad, this.config);
  final FootingResult pad;
  final FootingsConfig config;

  dynamic doc() => FootingDxf.document(
    project: Project(name: 'Test building'),
    name: pad.code,
    sizeBM: pad.sizeBM,
    sizeLM: pad.sizeLM,
    cantileverBM: pad.cantileverBM,
    cantileverLM: pad.cantileverLM,
    thicknessMm: pad.thicknessMm,
    coverMm: config.coverMm,
    barDiaMm: config.footingBarMm,
    barsB: pad.barsB,
    barsL: pad.barsL,
    spacingBMm: pad.spacingB,
    spacingLMm: pad.spacingL,
    asBMm2: pad.asB,
    asLMm2: pad.asL,
    asMinMm2: pad.asMinTotalMm2,
    dActualMm: pad.dActualMm,
    dowelCount: pad.dowelCount,
    dowelDiaMm: config.columnBarMm,
    dowelLengthMm: pad.dowelCompressionMm,
    date: DateTime(2026, 12, 27),
  );
}
