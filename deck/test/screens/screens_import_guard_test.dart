// A screen nobody imports is a screen the app never opens.
//
// This branch carried two columns pages: lib/screens/column/columns_screen.dart,
// which routes.dart imports and the nav opens, and lib/screens/columns_screen.dart,
// which nothing in lib imported - only two tests did. The tests passed on a page
// no reader could reach, and the reachable page was covered by one test that
// shared none of it. A green run said the columns page was tested; it was not.
//
// So the rule is the import graph itself: every file under lib/screens is
// imported by some file in lib, or it is named here with the reason it is still
// in the tree. A test importing a file does not make it live - that is exactly
// the hole this guards.
//
// One directive can name two files. `import 'a.dart' if (dart.library.html)
// 'a_web.dart' as impl;` is a single statement, and the web target is only ever
// named on its second line. The first version of this guard read the first
// quoted string of an `import` line and stopped, so every conditional target
// looked dead - four of them in this tree. A guard that calls a live file dead
// teaches the reader to wave it through, which costs more than the guard earns.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Screen files no file in lib imports, each with why it is still here.
///
/// An entry is a finding waiting for a decision, not a licence: the guard fails
/// if a listed file disappears or becomes imported, so the list cannot rot into
/// a permanent allowance.
const Map<String, String> kUnrouted = <String, String>{};
// It held lib/screens/walls_clause_guide_screen.dart for one commit: found
// unrouted on 2026-12-28, and routed in the next one, which emptied the map.
// An exception that stays an exception becomes a habit.

final RegExp _quoted = RegExp(r'''['"]([^'"]+)['"]''');
final RegExp _directiveStart = RegExp(r'^(?:import|export|part)\s+');

/// Every dart file under lib, as paths relative to the package root.
List<String> _libFiles() => Directory('lib')
    .listSync(recursive: true)
    .whereType<File>()
    .map((File f) => f.path)
    .where((String p) => p.endsWith('.dart'))
    .toList();

/// The lib paths some file in [lib] imports, exports or parts in.
Set<String> _reached(List<String> lib) {
  final Set<String> reached = <String>{};
  for (final String f in lib) {
    for (final String uri in directiveUris(File(f).readAsStringSync())) {
      final String target = _resolve(f, uri);
      if (target.isNotEmpty) reached.add(target);
    }
  }
  return reached;
}

/// Every uri the import, export and part directives of [src] name.
///
/// A directive runs from its keyword to its `;`, which can be several lines
/// later: conditional imports put the second uri there. A commented-out import
/// is not a directive and does not count as reach, which is why comments are
/// stripped before anything is matched.
List<String> directiveUris(String src) {
  final List<String> uris = <String>[];
  final StringBuffer open = StringBuffer();
  for (final String raw in src.split('\n')) {
    final String line = _uncommented(raw).trim();
    if (open.isEmpty && !_directiveStart.hasMatch(line)) continue;
    open.write(' ');
    open.write(line);
    final String text = open.toString();
    if (!_closed(text)) continue;
    for (final RegExpMatch m in _quoted.allMatches(text)) {
      uris.add(m.group(1)!);
    }
    open.clear();
  }
  return uris;
}

/// [line] with any `//` comment removed, leaving quoted text alone.
String _uncommented(String line) {
  String? q;
  for (int i = 0; i < line.length - 1; i++) {
    final String c = line[i];
    if (q != null) {
      if (c == q) q = null;
      continue;
    }
    if (c == '"' || c == "'") {
      q = c;
      continue;
    }
    if (c == '/' && line[i + 1] == '/') return line.substring(0, i);
  }
  return line;
}

/// True when [text] holds a `;` outside a quoted uri: the directive is closed.
bool _closed(String text) {
  String? q;
  for (int i = 0; i < text.length; i++) {
    final String c = text[i];
    if (q != null) {
      if (c == q) q = null;
      continue;
    }
    if (c == '"' || c == "'") {
      q = c;
      continue;
    }
    if (c == ';') return true;
  }
  return false;
}

/// The lib path an import in [from] points at, or '' for a dart: or foreign
/// package import. Relative imports are resolved against the importing file's
/// own directory, which is the only place they can mean anything.
String _resolve(String from, String uri) {
  if (uri.startsWith('dart:') || uri.startsWith('package:flutter')) return '';
  if (uri.startsWith('package:astruct/')) {
    return 'lib/${uri.substring('package:astruct/'.length)}';
  }
  if (uri.startsWith('package:')) return '';
  final List<String> out = <String>[];
  for (final String part in <String>[
    ...from.substring(0, from.lastIndexOf('/')).split('/'),
    ...uri.split('/'),
  ]) {
    if (part.isEmpty || part == '.') continue;
    if (part == '..') {
      if (out.isNotEmpty) out.removeLast();
      continue;
    }
    out.add(part);
  }
  return out.join('/');
}

void main() {
  test('every screen file under lib/screens is imported by something in lib',
      () {
    final List<String> lib = _libFiles();
    expect(lib, isNotEmpty, reason: 'the guard read no lib files at all');

    final Set<String> reached = _reached(lib);

    final List<String> dead = <String>[
      for (final String s in lib)
        if (s.startsWith('lib/screens/') &&
            !reached.contains(s) &&
            !kUnrouted.containsKey(s))
          s,
    ];
    expect(
      dead,
      isEmpty,
      reason: 'screen files no file in lib imports - the app never opens them, '
          'and a test importing one does not count:\n${dead.join('\n')}',
    );

    for (final MapEntry<String, String> e in kUnrouted.entries) {
      expect(File(e.key).existsSync(), isTrue,
          reason: '${e.key} is listed as unrouted and is not there any more: '
              'drop the entry');
      expect(reached.contains(e.key), isFalse,
          reason: '${e.key} is imported now: drop it from kUnrouted '
              '(${e.value})');
    }
  });

  test('a web-only target is still a target', () {
    final List<String> lib = _libFiles();
    final Set<String> reached = _reached(lib);
    final List<String> web = <String>[
      for (final String p in lib)
        if (p.endsWith('_web.dart')) p,
    ];
    expect(web, isNotEmpty, reason: 'no web targets in the tree: this test '
        'has stopped checking anything');
    final List<String> orphan = <String>[
      for (final String p in web)
        if (!reached.contains(p)) p,
    ];
    expect(
      orphan,
      isEmpty,
      reason: 'these files are the web half of a conditional import and the '
          'guard does not see the directive that names them:\n'
          '${orphan.join('\n')}',
    );
  });

  test('a conditional import names both of its files', () {
    const String src = "import 'release_source.dart'\n"
        "    if (dart.library.html) 'release_source_web.dart'\n"
        "    as impl;\n";
    expect(
      directiveUris(src),
      <String>['release_source.dart', 'release_source_web.dart'],
    );
  });

  test('a commented-out import is not a reach', () {
    const String src = "// import 'dead.dart';\n"
        "import 'live.dart'; // import 'also_dead.dart';\n";
    expect(directiveUris(src), <String>['live.dart']);
  });

  test('a directive that spans three lines still closes once', () {
    const String src = "export 'a.dart'\n"
        "    show A,\n"
        "    B;\n"
        "import 'b.dart';\n";
    expect(directiveUris(src), <String>['a.dart', 'b.dart']);
  });
}
