import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/frame/beam_model.dart';
import 'package:astruct/engine/design/frame/influence_line.dart';
import 'package:astruct/painters/influence_sheet_painter.dart';
import 'package:astruct/theme/tokens.dart';

/// The combined sheet: every line of one beam on one page, and the table of
/// values underneath read back against the engine that produced them.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  BeamModel beam() => BeamModel(
    spans: const [6.0],
    supports: const [SupportKind.pin, SupportKind.roller],
    label: 'B1',
  );

  InfluenceSet set() =>
      influenceLines(beam(), sections: const [3.0], steps: 60);

  Future<Uint8List> render(InfluenceSheetPainter p,
      {int w = 700, int h = 620}) async {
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

  InfluenceSheetPainter sheet() => InfluenceSheetPainter(
    t: AppTokens.light,
    model: beam(),
    set: set(),
    ordinateUnit: 'm',
    sectionX: 3.0,
    rightOfSectionLabel: 'Q right of the section',
    leftOfSectionLabel: 'Q left of the section',
  );

  test('every line of the set is on the sheet', () {
    final p = sheet();
    expect(p.lines.length, 4, reason: 'two reactions, one shear, one moment');
    expect(p.tableRows().length, greaterThanOrEqualTo(4));
  });

  test('the table carries the engine values, not a second calculation', () {
    final s = set();
    final rows = sheet().tableRows();
    final moment = rows.firstWhere((r) => r[0].startsWith('M'));
    expect(moment[1], '1.50');
    expect(moment[2], 'm');
    // Two rows for the one section, each named for its own side: a single row
    // with '0.500 / -0.500' left the reader to guess which was which.
    final shear = rows.where((r) => r[0].startsWith('Q')).toList();
    expect(shear.length, 2);
    expect(shear[0][1], '0.500');
    expect(shear[1][1], '-0.500');
    expect(shear[0][0], isNot(shear[1][0]), reason: 'the two sides are named');
    final reaction = rows.firstWhere((r) => r[0].startsWith('R'));
    expect(reaction[1], '1.00');
    expect(s.moments.first.maxValue, closeTo(1.5, 1e-9));
  });

  test('the sheet draws: four panels, the beam, the table', () async {
    final bytes = await render(sheet());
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
    expect(inked, greaterThan(4000));
    expect(steel, greaterThan(500));
  });

  test('the same sheet draws the same picture twice', () async {
    expect(await render(sheet()), equals(await render(sheet())));
  });
}
