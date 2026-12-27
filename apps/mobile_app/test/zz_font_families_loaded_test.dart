// Every face the app ships is a face the goldens draw with.
//
// `pubspec.yaml` declares four families and the app's theme names them, but
// `loadAppFonts()` loaded two of them and the variable Manrope instead of the
// seven statics. So every golden in the repo drew Latin at ExtraLight 200 while
// the app drew 400-800, and drew Arabic with Noto instead of the Plex face the
// theme asks for first - the language chip that reads «عربي» came out as
// disconnected letters, and that picture was read as a screen defect for two
// rounds.
//
// The rule is the same shape as the other guards here: the list of faces lives
// in pubspec.yaml, and a family declared there and not loaded here fails by
// name. A new font added to the pubspec and not to the harness is a silent
// wrong picture, which is the one thing a golden cannot afford.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

List<String> _declared() {
  final lines = File('pubspec.yaml').readAsLinesSync();
  final names = <String>[];
  var inFonts = false;
  for (final line in lines) {
    if (RegExp(r'^  fonts:\s*$').hasMatch(line)) {
      inFonts = true;
      continue;
    }
    if (!inFonts) continue;
    // The block ends at the next top-level key under flutter:.
    if (RegExp(r'^  [a-z_]+:\s*$').hasMatch(line) && !line.contains('fonts:')) {
      inFonts = false;
      continue;
    }
    final m = RegExp(r'^\s*- family:\s*(\S+)\s*$').firstMatch(line);
    if (m != null) names.add(m.group(1)!);
  }
  return names;
}

void main() {
  test('every family the app ships is loaded for the goldens', () {
    final declared = _declared();
    expect(
      declared.length,
      greaterThanOrEqualTo(3),
      reason: 'the pubspec parse found $declared - a parser that reads nothing '
          'would pass this test on an empty list',
    );

    final harness = File('test/app_fonts.dart').readAsStringSync();
    final missing = [
      for (final family in declared)
        if (!harness.contains("load(\n    '$family',") &&
            !harness.contains("load('$family',"))
          family,
    ];
    expect(
      missing,
      isEmpty,
      reason: 'these families are declared in pubspec.yaml and not loaded by '
          'test/app_fonts.dart, so every golden draws them with a fallback '
          'face: ${missing.join(', ')}',
    );
  });

  test('and the Manrope faces loaded are the static instances, not the variable file', () {
    final harness = File('test/app_fonts.dart').readAsStringSync();
    expect(
      harness.contains("'assets/fonts/Manrope.ttf'"),
      isFalse,
      reason: 'Manrope.ttf is the variable face: the renderer does not apply '
          'fontWeight to it, so every string is drawn at 200 while the app '
          'draws 400-800',
    );
    for (final weight in [200, 300, 400, 500, 600, 700, 800]) {
      expect(
        harness.contains('Manrope-w$weight.ttf'),
        isTrue,
        reason: 'the app ships Manrope-w$weight and the harness does not load it',
      );
    }
  });
}
