// The column section key is written by hand in nine places, and it is a
// contract between a writer and a reader that nobody signed.
//
// `columnSectionsOf` wrote `C3#4` and `C3`; the plane frame and the design's
// held-section lookup read `C3-G2`. One of the three formats had readers and no
// writer at all, so the plane frame solved every column on the model's single
// side and the design's lookup never found a section - both in silence.
//
// `columnSectionKey` in column_sections.dart is the one function that owns the
// format now, and `columnSectionsOf` writes what it says. This test does not
// demand that the nine sites become one call - that is its own change - it
// holds the count: a new hand-written key is a new contract nobody signed.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The shapes a column section key is built with by hand.
final List<RegExp> _byHand = <RegExp>[
  RegExp(r'\$column#'),
  RegExp(r'\$\{(?:col|c|loc)\.id\}#'),
  RegExp(r'\$id#'),
  RegExp(r'\$\{(?:col|c|loc)\.id\}-G'),
  RegExp(r'\$column-G'),
  RegExp(r'\$id-G'),
];

/// Measured on the tree that first made `C3-G2` writable.
const int _ceiling = 9;

/// The one file allowed to know the format: it defines `columnSectionKey`.
const String _owner = 'lib/engine/input/tools/column_sections.dart';

void main() {
  test('the column section key is not built by hand in more places', () {
    final List<String> sites = <String>[];
    for (final FileSystemEntity e
        in Directory('lib').listSync(recursive: true, followLinks: false)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      if (e.path == _owner) continue;
      final List<String> lines = e.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final String l = lines[i];
        if (l.trimLeft().startsWith('//')) continue;
        for (final RegExp r in _byHand) {
          if (r.hasMatch(l)) {
            sites.add('${e.path}:${i + 1}  ${l.trim()}');
            break;
          }
        }
      }
    }
    expect(sites.length, lessThanOrEqualTo(_ceiling),
        reason: 'the column section key is built by hand in ${sites.length} '
            'places, against a ceiling of $_ceiling. Every new one is a format '
            'the reader on the other side may not share - that is how the plane '
            'frame came to solve every column on one side. Use columnSectionKey '
            'from $_owner.\n${sites.join('\n')}');
    // ignore: avoid_print
    print('column section key: ${sites.length} hand-written sites, ceiling '
        '$_ceiling');
  });
}
