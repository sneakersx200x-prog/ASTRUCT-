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

final RegExp _directive = RegExp(
  r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''',
  multiLine: true,
);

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
    final List<String> lib = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .map((File f) => f.path)
        .where((String p) => p.endsWith('.dart'))
        .toList();
    expect(lib, isNotEmpty, reason: 'the guard read no lib files at all');

    final Set<String> reached = <String>{};
    for (final String f in lib) {
      for (final RegExpMatch m in _directive.allMatches(File(f).readAsStringSync())) {
        final String target = _resolve(f, m.group(1)!);
        if (target.isNotEmpty) reached.add(target);
      }
    }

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
}
