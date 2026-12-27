import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/frame/beam_model.dart';
import 'package:astruct/engine/design/frame/influence_line.dart';
import 'package:astruct/painters/influence_line_painter.dart';
import 'package:astruct/theme/tokens.dart';

/// Influence lines: solved by the engine, drawn, and read back off the drawing.
///
/// A simply supported 6 m beam with the section at midspan has answers that can
/// be written down by hand - the moment influence line peaks at L/4 = 1.5 m at
/// midspan, the shear jumps between +0.5 and -0.5 - so the engine and the
/// drawing are both held against numbers that were not taken from either.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  BeamModel beam() => BeamModel(
    spans: const [6.0],
    supports: const [SupportKind.pin, SupportKind.roller],
    label: 'B1',
  );

  InfluenceSet lines() =>
      influenceLines(beam(), sections: const [3.0], steps: 60);

  Future<Uint8List> render(InfluenceLinePainter p,
      {int w = 560, int h = 300}) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      Paint()..color = const Color(0xFFFFFFFF),
    );
    p.paint(canvas, Size(w.toDouble(), h.toDouble()));
    final img = await recorder.endRecording().toImage(w, h);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  }

  test('the engine answers the hand numbers', () {
    final s = lines();
    expect(s.stable, isTrue);
    expect(s.reactions.length, 2);
    // A unit load at midspan: each reaction carries half of it.
    expect(s.reactions[0].maxValue, closeTo(1.0, 1e-9));
    // Shear at midspan: +0.5 just left of the section, -0.5 just right.
    expect(s.shears.first.maxValue, closeTo(0.5, 1e-6));
    expect(s.shears.first.minValue, closeTo(-0.5, 1e-6));
    // Moment at midspan: x(L - x)/L with x = 3 gives 1.5 m.
    expect(s.moments.first.maxValue, closeTo(1.5, 1e-6));
    expect(s.moments.first.xAtMaxValue, closeTo(3.0, 1e-9));
  });

  test('the drawing writes the engine number on the peak', () {
    final s = lines();
    final p = InfluenceLinePainter(
      t: AppTokens.light,
      model: beam(),
      line: s.moments.first,
      ordinateUnit: 'm',
    );
    final drawn = p.ordinates();
    expect(drawn.length, 1, reason: 'a moment line does not go below the axis');
    expect(drawn.first.$1, closeTo(s.moments.first.xAtMaxValue, 1e-9));
    expect(drawn.first.$2, closeTo(s.moments.first.maxValue, 1e-9));
    expect(p.ordinateText(drawn.first.$2), '1.50 m');
  });

  test('the shear line is drawn with both signs, at the jump', () {
    final s = lines();
    final p = InfluenceLinePainter(
      t: AppTokens.light,
      model: beam(),
      line: s.shears.first,
    );
    final drawn = p.ordinates();
    expect(drawn.length, 2);
    expect(drawn[0].$2, closeTo(0.5, 1e-6));
    expect(drawn[1].$2, closeTo(-0.5, 1e-6));
  });

  test('the drawing is a drawing: the beam, its supports, its length, the line',
      () async {
    final s = lines();
    final p = InfluenceLinePainter(
      t: AppTokens.light,
      model: beam(),
      line: s.moments.first,
      ordinateUnit: 'm',
      title: 'خط تأثير العزم',
    );
    final bytes = await render(p);
    final codec = await ui.instantiateImageCodec(bytes);
    final img = (await codec.getNextFrame()).image;
    final data = await img.toByteData();
    final px = data!.buffer.asUint8List();

    var inked = 0, steel = 0;
    for (var i = 0; i < px.length; i += 4) {
      final r = px[i], g = px[i + 1], b = px[i + 2], a = px[i + 3];
      if (a == 0) continue;
      if (r < 240 || g < 240 || b < 240) inked++;
      if (b > r + 40 && b > 120) steel++;
    }
    expect(inked, greaterThan(2000), reason: 'the drawing must be drawn');
    expect(steel, greaterThan(150), reason: 'the influence line itself: $steel');
  });

  test('the same line draws the same picture twice', () async {
    final s = lines();
    InfluenceLinePainter p() => InfluenceLinePainter(
      t: AppTokens.light,
      model: beam(),
      line: s.moments.first,
      ordinateUnit: 'm',
    );
    expect(await render(p()), equals(await render(p())));
  });
}
