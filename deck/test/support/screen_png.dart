// A picture for a person to look at, produced by a test that asserts numbers.
//
// The tests in this folder used to compare goldens. A golden is a file the
// integrator has to carry, and a missing one fails a tree that is otherwise
// correct; a picture a person reads is not a test. So the tests below assert
// the geometry and the structure, and this helper writes the same frame to
// build/screens/ for the eye.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Renders the boundary behind [key] and writes it to build/screens/<name>.png.
Future<File> savePng(WidgetTester t, GlobalKey key, String name) async {
  final RenderRepaintBoundary boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  late Uint8List bytes;
  await t.runAsync(() async {
    final ui.Image image = await boundary.toImage();
    final ByteData? data =
        await image.toByteData(format: ui.ImageByteFormat.png);
    bytes = data!.buffer.asUint8List();
  });
  final File out = File('build/screens/$name.png');
  out.parent.createSync(recursive: true);
  out.writeAsBytesSync(bytes);
  return out;
}
