// A screen whose content is taller than the viewport must scroll, or the rows
// below the edge cannot be reached. The frame tab was reported that way; it
// turned out to scroll from its root already, and the audit of all seventeen
// screens is docs/screens-scroll-audit.md. This test keeps the family caught by
// name: a new *_screen.dart with no scroll widget at all is red before anyone
// photographs it.
//
// What it cannot see: a screen that scrolls somewhere but whose root is a bare
// Column. test/screens_360_test.dart pumps every screen at 1080x2400 for that,
// where an overflowing Column throws.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const List<String> _exempt = <String>[
  // A centered placeholder: mainAxisSize.min inside a ConstrainedBox, and it is
  // not in the nav, so nothing can sit below the edge.
  'lib/screens/placeholder_screen.dart',
];

const List<String> _scrollWidgets = <String>[
  'ListView(',
  'ListView.builder(',
  'ListView.separated(',
  'SingleChildScrollView(',
  'CustomScrollView(',
  'NestedScrollView(',
  'GridView(',
];

void main() {
  test('every screen has a scroll view', () {
    final List<String> offenders = <String>[];
    for (final FileSystemEntity e in Directory('lib/screens').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('_screen.dart')) {
        continue;
      }
      final String path = e.path.replaceAll('\\', '/');
      if (_exempt.contains(path)) {
        continue;
      }
      final String src = e.readAsStringSync();
      if (!_scrollWidgets.any(src.contains)) {
        offenders.add(path);
      }
    }
    expect(offenders, isEmpty,
        reason: 'a screen with no scroll view cannot reach content below the edge: '
            '${offenders.join(', ')}');
  });

  test('the frame screen scrolls from its root', () {
    final String src = File('lib/screens/frame/portal_frame_screen.dart').readAsStringSync();
    expect(
        RegExp(r'return Material\(\s*type: MaterialType\.transparency,\s*child: ListView\(')
            .hasMatch(src),
        isTrue,
        reason: 'the frame tab must return a ListView, not a bare Column: the Base '
            'row and the joint checks sit below the edge at 1080x2400');
  });
}
