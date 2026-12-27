import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/beam_dxf.dart';
import 'package:astruct/engine/design/beam/beam_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/tools/bar_schedule.dart';

/// The beam's shop drawing, built from the engine's bar layout and then read
/// back as a DXF.
///
/// The file is parsed, not merely produced: a DXF that opens and carries no
/// entity is a file that costs a draughtsman a morning. The checks hold the
/// layers, the bar count against the engine's own call, the four dimensions and
/// the notes that carry the numbers the member was designed to.
void main() {
  // A 250 x 600 beam over 6.00 m: the design's own numbers, and the bar layout
  // the engine works out for the steel it asked for.
  const widthMm = 250.0;
  const depthMm = 600.0;
  const coverMm = 25.0;
  const stirrupMm = 8.0;
  const spacingMm = 150.0;
  const asPos = 603.0;
  const asNeg = 339.0;
  // The minimum steel is the engine's, asked for rather than typed: a fixture
  // that carries its own number tests the drawing against itself, and stays
  // green after the truth has moved.
  final asMin = beamAsMinMm2(
    widthMm: widthMm,
    effectiveDepthMm: 567,
    depthMm: depthMm,
    fcu: 30,
    fy: 400,
    asFlexMm2: asPos,
    mildSteel: false,
  ).mm2;

  final bottom = beamBarLayout(
    requiredMm2: asPos,
    widthMm: widthMm,
    coverMm: coverMm,
    sheetMm: hisBeamBottomMm,
    stirrupMm: stirrupMm,
  );
  final top = beamBarLayout(
    requiredMm2: asNeg,
    widthMm: widthMm,
    coverMm: coverMm,
    sheetMm: hisBeamTopMm,
    stirrupMm: stirrupMm,
  );

  BeamDxfBuild build() => BeamDxfBuild(
    bottom: bottom,
    top: top,
    widthMm: widthMm,
    depthMm: depthMm,
    coverMm: coverMm,
    stirrupMm: stirrupMm,
    spacingMm: spacingMm,
    asPos: asPos,
    asNeg: asNeg,
    asMin: asMin,
  );

  test('the drawing opens as a millimetre DXF with its layers', () {
    final doc = build().doc();
    final dxf = doc.toDxf();
    expect(RegExp(r'^\s*0\s*\nSECTION').hasMatch(dxf), isTrue);
    expect(dxf.trimRight().endsWith('EOF'), isTrue);
    expect(dxf.contains('\$INSUNITS'), isTrue);
    for (final layer in [
      BeamDxf.outline,
      BeamDxf.bars,
      BeamDxf.links,
      BeamDxf.dims,
      BeamDxf.notes,
      BeamDxf.title,
    ]) {
      expect(dxf.contains(layer), isTrue, reason: 'layer $layer is missing');
    }
  });

  test('the bars drawn are the bars the engine called', () {
    final doc = build().doc();
    final dxf = doc.toDxf();

    // The layout is the engine's, and the drawing draws it: one circle per bar
    // on the section, and the call's own label on the sheet.
    expect(bottom.count, greaterThanOrEqualTo(2));
    expect(top.count, greaterThanOrEqualTo(2));
    expect('CIRCLE'.allMatches(dxf).length, bottom.count + top.count,
        reason: 'bottom ${bottom.label} + top ${top.label}');
    expect(dxf.contains(bottom.label), isTrue);
    expect(dxf.contains(top.label), isTrue);
    expect(doc.entities.where((e) => e.layer == BeamDxf.bars).length,
        greaterThanOrEqualTo(bottom.count + top.count));
  });

  test('the drawing is dimensioned, and the numbers are the engine numbers', () {
    final doc = build().doc();
    final dxf = doc.toDxf();

    // The span, the depth, the width and the depth again on the section.
    expect('DIMENSION'.allMatches(dxf).length, greaterThanOrEqualTo(4));
    expect(dxf.contains('250 x 600 mm'), isTrue);
    expect(dxf.contains('COVER 25 mm'), isTrue);
    expect(dxf.contains('LINKS Ø8 @ 150 c/c'), isTrue);
    expect(dxf.contains('As 603 mm2'), isTrue);
    // The drawing prints the engine's floor, rounded the way the note prints it.
    expect(dxf.contains('As min = ${asMin.toStringAsFixed(0)} mm2'), isTrue,
        reason: 'the floor on the sheet is the engine\'s ${asMin.toStringAsFixed(1)}');
    // The span is on the sheet, in metres, from the number it was handed.
    expect(dxf.contains('SPAN 6.00 m'), isTrue);
  });
}

/// The one place the drawing's numbers are assembled, so the three tests build
/// the same sheet.
class BeamDxfBuild {
  const BeamDxfBuild({
    required this.bottom,
    required this.top,
    required this.widthMm,
    required this.depthMm,
    required this.coverMm,
    required this.stirrupMm,
    required this.spacingMm,
    required this.asPos,
    required this.asNeg,
    required this.asMin,
  });

  final BeamBarLayout bottom;
  final BeamBarLayout top;
  final double widthMm;
  final double depthMm;
  final double coverMm;
  final double stirrupMm;
  final double spacingMm;
  final double asPos;
  final double asNeg;
  final double asMin;

  dynamic doc() => BeamDxf.document(
    project: Project(name: 'Test building'),
    name: 'B1',
    spanM: 6.0,
    widthMm: widthMm,
    depthMm: depthMm,
    coverMm: coverMm,
    stirrupMm: stirrupMm,
    stirrupSpacingMm: spacingMm,
    asPosMm2: asPos,
    asNegMm2: asNeg,
    asMinMm2: asMin,
    bottom: bottom,
    top: top,
    date: DateTime(2026, 12, 27),
  );
}
