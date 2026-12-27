import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_two_way.dart';
import 'package:astruct/painters/slab_panel_3d_painter.dart';
import 'package:astruct/theme/tokens.dart';

/// The 3D view of a slab panel, painted and then read back as pixels.
///
/// A painter that throws nothing and draws nothing is the failure this catches:
/// the picture is rendered to an image, and the image is asked what is on it -
/// steel on both plates, an outline, the leader's number, the two span
/// dimensions - and whether the same panel paints the same picture twice.
void main() {
  final design = designTwoWaySolid(
    shortSpan: 4.0,
    longSpan: 5.0,
    wuKnm2: 12.0,
    wDeadKnm2: 6.0,
    wLiveKnm2: 3.0,
    fcu: 30,
    fy: 400,
    coverMm: 25,
    barMm: 12,
    shortContinuity: 1,
    longContinuity: 1,
  )!;

  SlabPanel3DPainter painter({double turn = 0.55}) => SlabPanel3DPainter(
    t: AppTokens.light,
    turn: turn,
    longSpan: design.longSpan,
    shortSpan: design.shortSpan,
    thicknessMm: design.thickness,
    bottomShort: design.bars[0],
    bottomLong: design.bars[2],
    topShortMm: 900,
    topLongMm: 900,
    topShortSpacing: design.bars[1].spacingMm,
    topLongSpacing: design.bars[3].spacingMm,
    label: '${design.thickness.toStringAsFixed(0)} mm',
  );

  Future<Uint8List> render(
    SlabPanel3DPainter p, {
    int w = 600,
    int h = 420,
  }) async {
    final recorder = ui.PictureRecorder();
    p.paint(Canvas(recorder), Size(w.toDouble(), h.toDouble()));
    final image = await recorder.endRecording().toImage(w, h);
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    return data!.buffer.asUint8List();
  }

  test('the picture carries steel on the plate and an outline', () async {
    final bytes = await render(painter());
    expect(bytes.length, 600 * 420 * 4);

    var steel = 0, ink = 0, blank = 0;
    var minX = 600, maxX = 0;
    for (var i = 0; i < bytes.length; i += 4) {
      final r = bytes[i], g = bytes[i + 1], b = bytes[i + 2], a = bytes[i + 3];
      // Nothing paints the canvas itself, so the frame around the drawing is
      // transparent; the drawing is what has a colour.
      if (a == 0) {
        blank++;
        continue;
      }
      final px = (i ~/ 4) % 600;
      if (b > r + 30 && b > 90) steel++;
      if (r < 90 && g < 90 && b < 90) ink++;
      if (px < minX) minX = px;
      if (px > maxX) maxX = px;
    }
    // The steel is drawn at both plates, on every bar line: a picture with a
    // few blue pixels is a picture of a smudge.
    expect(steel, greaterThan(400), reason: 'steel pixels: $steel');
    // The edges, the leader and the two dimension strings.
    expect(ink, greaterThan(200), reason: 'ink pixels: $ink');
    // The panel fills the frame, not a corner of it.
    expect(maxX - minX, greaterThan(450),
        reason: 'the drawing spans ${maxX - minX} of 600 px');
    expect(blank, greaterThan(0), reason: 'the frame around the drawing');
  });

  test('the same panel paints the same picture twice', () async {
    final a = await render(painter());
    final b = await render(painter());
    expect(a, equals(b),
        reason: 'the concrete texture is seeded from the panel, not the clock');
  });

  test('turning the panel changes the picture', () async {
    final a = await render(painter(turn: 0.55));
    final b = await render(painter(turn: 1.10));
    expect(a, isNot(equals(b)),
        reason: 'a view that does not turn is a picture, not a view');
  });

  testWidgets('the widget draws and says what it is', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SlabPanel3D(
            t: AppTokens.light,
            design: design,
            thicknessMm: design.thickness,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(SlabPanel3D), findsOneWidget);
    // The note under the picture carries the panel's own numbers.
    expect(
      find.textContaining('${design.thickness.toStringAsFixed(0)} mm apart'),
      findsOneWidget,
    );
    expect(find.textContaining('5.0 x 4.0 m'), findsOneWidget);
  });
}
