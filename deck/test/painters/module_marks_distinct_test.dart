// Every module's mark has to be its own drawing.
//
// Four pairs were drawn identically - the wall and its guide, the beam and the
// tie, the footing and the pile cap, the frame and the earthquake - and a list
// of repeated shapes is a list a reader cannot move through without reading
// every label. This test renders each mark and compares the pixels: two marks
// with the same fingerprint are the same drawing, whatever the code says.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/painters/module_mark_painter.dart';

/// The marks this app draws, by the nav id that carries them.
const List<String> marked = <String>[
  'slab',
  'beams',
  'tie_beams',
  'columns',
  'footings',
  'pile_cap',
  'stair',
  'flat_slab',
  'walls',
  'walls_guide',
  'portal_frame',
  'seismic',
];

Future<(int, bool)> _fingerprint(String id) async {
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  final Canvas canvas = Canvas(recorder);
  ModuleMarkPainter(
    id: id,
    ink: const Color(0xFF1040A0),
    steel: const Color(0xFFB01020),
  ).paint(canvas, const Size(24, 24));
  final ui.Image image = await recorder.endRecording().toImage(24, 24);
  final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  final Uint8List bytes = data!.buffer.asUint8List();
  int hash = 7;
  bool drew = false;
  for (int i = 3; i < bytes.length; i += 4) {
    if (bytes[i] != 0) drew = true;
    hash = (hash * 31 + bytes[i - 3] + bytes[i] * 3) & 0x3fffffff;
  }
  return (hash, drew);
}

void main() {
  test('every marked module has a mark of its own', () async {
    final Map<String, int> seen = <String, int>{};
    final List<String> same = <String>[];
    final List<String> blank = <String>[];
    for (final String id in marked) {
      expect(hasModuleMark(id), isTrue, reason: '$id carries no mark');
      final (int hash, bool drew) = await _fingerprint(id);
      if (!drew) blank.add(id);
      for (final MapEntry<String, int> e in seen.entries) {
        if (e.value == hash) same.add('$id = ${e.key}');
      }
      seen[id] = hash;
    }
    expect(blank, isEmpty, reason: 'a mark that paints nothing is no mark');
    expect(same, isEmpty,
        reason: 'these pairs are the same drawing, and a reader cannot tell '
            'the two rows apart without reading them: ${same.join(', ')}');
  });

  test('a module with no element of its own falls back to its icon', () {
    for (final String id in <String>['projects', 'dashboard', 'inputs', 'tank']) {
      expect(hasModuleMark(id), isFalse,
          reason: '$id has no element this painter knows, so it must not be '
              'given an invented drawing');
    }
  });
}
