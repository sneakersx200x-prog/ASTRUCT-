// A sheet drawn with no SheetScope above it falls back to the dark palette, and
// on a light page that is near-white ink on a white card.
//
// SheetPalette.of used to assert that, and the assert was right and in the
// wrong place: it fired while a widget test was building the screen, so the
// screen never appeared, every finder after it found nothing, and one missing
// scope read as 355 broken tests - with the reason lost, because the gate's
// verdict was going into a file nobody printed.
//
// The guard lives here instead. It needs no widget tree, so it cannot kill a
// screen. The list is shrink-only: a file that stops offending has to leave it.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const String _list = 'test/no_unscoped_material_app.txt';

/// A file offends when it pumps a MaterialApp and never names the scope that
/// has to sit above it.
bool _offends(String text) {
  if (!text.contains('MaterialApp(')) return false;
  if (text.contains('appFrame(')) return false;
  if (text.contains('appSheetScope(')) return false;
  if (text.contains('SheetScope(')) return false;
  return true;
}

void main() {
  test('no test file pumps a MaterialApp with no sheet scope above it', () {
    final listed = <String>{};
    for (final line in File(_list).readAsLinesSync()) {
      final name = line.trim();
      if (name.isEmpty || name.startsWith('#')) continue;
      listed.add(name);
    }

    final offenders = <String>{};
    for (final entity in Directory('test').listSync(recursive: true)) {
      if (entity is! File) continue;
      if (!entity.path.endsWith('.dart')) continue;
      final name = entity.path.replaceFirst(RegExp(r'^test/'), '');
      // This file names both strings on purpose, and app_frame.dart is the
      // helper every other file is meant to use.
      if (name == 'no_unscoped_material_app_test.dart') continue;
      if (name == 'app_frame.dart') continue;
      if (_offends(entity.readAsStringSync())) offenders.add(name);
    }

    final added = offenders.difference(listed).toList()..sort();
    final gone = listed.difference(offenders).toList()..sort();

    expect(
      added,
      isEmpty,
      reason:
          'These files pump a MaterialApp and never name a sheet scope: '
          '$added. Wrap the tree with appFrame(...) or sheetScopeFor(...) from '
          'test/app_frame.dart - without it the sheet draws the dark palette '
          'on a light page and the text disappears.',
    );
    expect(
      gone,
      isEmpty,
      reason:
          'These files are on the list but no longer offend: $gone. The '
          'list only shrinks - delete their line from $_list.',
    );
  });
}
