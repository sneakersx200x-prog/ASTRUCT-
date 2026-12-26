// The app installs the sheet scope once, above every screen, and a screen that
// reads the palette without it draws the dark palette whatever page it is on.
//
// This holds the production root to that, now that the assert inside
// SheetPalette.of is gone. A static read is enough: the scope has to be built
// in main.dart, around the tree, and the app has to be run.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('main.dart builds the app inside a SheetScope', () {
    final main = File('lib/main.dart').readAsStringSync();
    expect(
      main.contains('SheetScope('),
      isTrue,
      reason:
          'main.dart no longer builds a SheetScope. Every sheet then falls '
          'back to the dark palette, and a sheet on a light page is white on '
          'white.',
    );
    expect(
      main.contains('runApp('),
      isTrue,
      reason:
          'main.dart no longer runs an app; this guard is looking at the '
          'wrong file.',
    );
    final scope = main.indexOf('SheetScope(');
    final child = main.indexOf('child:', scope);
    expect(
      child,
      greaterThan(scope),
      reason: 'the SheetScope in main.dart has no child, so it wraps nothing.',
    );
  });
}
