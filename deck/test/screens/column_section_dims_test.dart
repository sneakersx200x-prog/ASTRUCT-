// The dimension lines, in pixels.
//
// The colour test (`test/painters/sheet_ink_contrast_test.dart`) proves the ink
// is visible; it cannot prove a line was drawn. This one draws the section the
// way the card does, on a transparent canvas, and counts the opaque pixels in
// the two lanes the dimensions live in. A painter that stops emitting `_dim`
// leaves those lanes empty and this fails, whatever the ink is.
//
// It is a Flutter test because a canvas is Flutter. It is not in the pure-Dart
// runner, so it runs where the app builds.
//
// NOT RUN BY THE AUTHOR. These three tests were written and never executed:
// the runner on this machine is pure Dart and has no Flutter SDK, so the canvas
// is not available. They are here to be run for the first time by whoever
// builds the app - this is a new guard, not a guard that was seen passing.
@Tags(<String>['golden'])
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/painters/column_section_painter.dart';
import 'package:astruct/theme/tokens.dart';

Future<ByteData> _render(Size size, {required bool withBarCall}) async {
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  final Canvas canvas = Canvas(recorder);
  ColumnSectionPainter(
    bMm: 300,
    hMm: 300,
    barCount: 16,
    coverMm: 40,
    barDiaMm: 16,
    tieDiaMm: 8,
    t: AppTokens.dark,
    withBarCall: withBarCall,
  ).paint(canvas, size);
  final ui.Image image =
      await recorder.endRecording().toImage(size.width.round(), size.height.round());
  final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  expect(data, isNotNull);
  return data!;
}

int _opaqueIn(ByteData data, Size size, {required int x0, required int y0, required int x1, required int y1}) {
  int n = 0;
  for (int y = y0; y < y1; y++) {
    for (int x = x0; x < x1; x++) {
      final int i = (y * size.width.round() + x) * 4;
      if (data.getUint8(i + 3) > 8) n++;
    }
  }
  return n;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const Size size = Size(300, 300);

  test('the dimension under the section is drawn', () async {
    // The bottom lane only. The bar call is off, so the one thing that can be
    // down there is the b dimension: line, two arrows, two extension lines.
    final ByteData data = await _render(size, withBarCall: false);
    final int ink = _opaqueIn(data, size, x0: 0, y0: 270, x1: 300, y1: 300);
    expect(ink, greaterThan(50),
        reason: 'the bottom lane holds the b dimension and nothing else');
  });

  test('the dimension beside the section is drawn', () async {
    final ByteData data = await _render(size, withBarCall: false);
    final int ink = _opaqueIn(data, size, x0: 270, y0: 0, x1: 300, y1: 300);
    expect(ink, greaterThan(50),
        reason: 'the right lane holds the h dimension and nothing else');
  });

  test('the lanes are empty when the section is not there', () async {
    // The guard has to fail for the right reason: a section with no bars draws
    // nothing at all, so an empty lane is not by itself evidence of a bug.
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(recorder);
    ColumnSectionPainter(
      bMm: 300,
      hMm: 300,
      barCount: 0,
      coverMm: 40,
      barDiaMm: 16,
      tieDiaMm: 8,
      t: AppTokens.dark,
      withBarCall: false,
    ).paint(canvas, size);
    final ui.Image image = await recorder.endRecording().toImage(300, 300);
    final ByteData data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    expect(_opaqueIn(data, size, x0: 0, y0: 270, x1: 300, y1: 300), 0);
  });
}
