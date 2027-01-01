// The guard on the pictures themselves.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'shot_fonts.dart';

void main() {
  testWidgets('a picture taken before the fonts are loaded is refused',
      (WidgetTester t) async {
    await t.pumpWidget(const MaterialApp(home: Text('x')));
    expect(
      () => shot(t, find.byType(Text), 'goldens/never_written.png'),
      throwsA(isA<StateError>()),
      reason: 'a picture without the fonts prints boxes and looks ordinary',
    );
  });

  test('every face a picture needs is on disk', () async {
    for (final MapEntry<String, List<String>> face in kShotFonts.entries) {
      for (final String path in face.value) {
        expect(File(path).existsSync(), isTrue,
            reason: '${face.key} is missing $path: the picture would print '
                'boxes, and a weight it does not carry would print as 400');
      }
    }
    // And loading them is what makes a shot legal.
    await loadShotFonts();
    expect(loadedFaces.length, kShotFonts.length,
        reason: 'every face the picture draws with is loaded, not just called');
  });
}
