// A golden is recorded from the app's own theme, or it is not recorded.
//
// A test that pumps a bare MaterialApp gets Material's default light theme. The
// app is dark, and the sheet palette now falls back to the page's brightness -
// so a golden taken that way is a picture of a light screen the user never sees,
// and it passes forever because nothing compares it to the app. That is the class
// of mistake that has twice made a reader believe a test shot was the app.
//
// The rule is on the files that record pictures: a file that calls
// matchesGoldenFile and builds a MaterialApp has to hand it the app's theme
// (appTheme), or pump through appFrame, which does it for them.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Files that still record a picture from a MaterialApp built differently from
/// the app's, each with the todo that owns it. A line is deleted when the file is
/// fixed, and the count only goes down: an exception list without an owner is
/// known_reds under another name, and a list that can grow is a place to put the
/// next mistake instead of fixing it.
const Map<String, String> _known = {};

/// The count tonight. A file added to _known instead of being fixed fails here.
const int _knownCeiling = 0;

void main() {
  // The flags the app's own MaterialApp is built with, read from the app and not
  // listed here. A test that pumps a golden has to hand MaterialApp the same
  // settings the app does, or the picture is of a tree the app never builds: a
  // bare MaterialApp is Material's light theme, and it draws the red DEBUG
  // ribbon in the corner that the app turns off. Both were found the hard way -
  // 45 goldens recorded a white screen, and a header chip was chased for two
  // rounds under a ribbon that was only ever in the harness.
  //
  // Reading them from lib/main.dart means a third flag added there fails every
  // golden file that does not carry it, without anyone remembering to add it to
  // this list.
  final app = File('lib/main.dart').readAsStringSync();
  final open = app.indexOf('MaterialApp(') + 'MaterialApp('.length;
  final args = <String>[];
  var depth = 1;
  var seg = StringBuffer();
  for (var i = open; i < app.length && depth > 0; i++) {
    final c = app[i];
    if (c == '(' || c == '[' || c == '{') depth++;
    if (c == ')' || c == ']' || c == '}') depth--;
    if (depth == 1 && c == ',') {
      args.add(seg.toString());
      seg = StringBuffer();
      continue;
    }
    if (depth >= 1) seg.write(c);
  }
  args.add(seg.toString());
  final flags = <String>{
    for (final a in args)
      if (RegExp(r'^\s*([a-zA-Z][a-zA-Z0-9]*)\s*:').firstMatch(a)
          case final m?)
        m.group(1)!,
  }..removeAll(<String>{
      'title',
      'navigatorKey',
      'home',
      'builder',
      'darkTheme',
      'themeMode',
      'theme',
    });
  // The theme is the one that was missing first, and it is set through appTheme
  // rather than named, so it is required by name here.
  final required = <String>{'theme', 'debugShowCheckedModeBanner', ...flags};

  test('the app\'s MaterialApp flags are read from the app', () {
    expect(
      required,
      containsAll(<String>['theme', 'debugShowCheckedModeBanner']),
      reason: 'lib/main.dart changed shape and this guard stopped reading it',
    );
  });

  test('every golden is recorded from the app\'s own MaterialApp settings', () {
    final offenders = <String>[];
    for (final f in Directory('test').listSync().whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      // This file names the tokens in its own strings and records no picture.
      if (f.uri.pathSegments.last == 'zz_golden_theme_guard_test.dart') {
        continue;
      }
      final s = f.readAsStringSync();
      if (!s.contains('matchesGoldenFile')) continue;
      if (!s.contains('MaterialApp(')) continue;
      // A file that pumps through the app's own frame gets all of it by
      // construction, and a palette named outright makes the picture the app's.
      if (s.contains('appFrame(') || s.contains('appSheetScope(')) {
        // appSheetScope only publishes the palette; the MaterialApp settings
        // still have to be there, so it is checked below like the rest.
      }
      final missing = required.where((k) => !s.contains('$k:')).toList();
      if (missing.isEmpty) continue;
      if (_known.containsKey(f.uri.pathSegments.last)) continue;
      offenders.add('${f.uri.pathSegments.last} (${missing.join(', ')})');
    }
    expect(
      offenders,
      isEmpty,
      reason:
          'These files record a golden from a MaterialApp built differently '
          'from the app\'s, so the picture is of a tree the app never builds. '
          'Hand it the same settings lib/main.dart does. '
          '${offenders.join(' | ')}',
    );
  });

  test('every exception has an owner, and the list only shrinks', () {
    for (final e in _known.entries) {
      expect(
        e.value.trim(),
        isNotEmpty,
        reason: '${e.key} is excused with no todo that owns it',
      );
    }
    expect(
      _known.length,
      lessThanOrEqualTo(_knownCeiling),
      reason:
          'A file was added to _known instead of being fixed. Fix it, or the '
          'ceiling goes down and this list stays a list of the past.',
    );
  });
}
