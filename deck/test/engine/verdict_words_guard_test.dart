// A page prints the check's state; it does not invent words from it.
//
// The pattern this guards against is a ternary on the verdict: `verdict == pass
// ? 'within' : 'over'`. It reads as a two-state world, so a row that came back
// NOT COMPUTED, CODE SILENT, NOT CHECKED BY THE ENGINE, NOT APPLICABLE or
// REVIEW prints "over" - a verdict on the element that nobody computed. A NaN
// made it worse before the guard in Check: both directions of the comparison are
// false, so the same two cells read as a pass or as a failure depending on which
// side the ternary was written.
//
// A switch is fine and is what the pages use: every state is named, and the rest
// print the engine's own word. Counting is fine too - a design asking "did any
// row fail" is a question about a list, not a label for a row.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The ternary this forbids, in a screen or a widget.
final RegExp _invents = RegExp(
  r'verdict\s*[!=]=\s*CheckVerdict\.(pass|fail)\s*\?',
);

/// Comparisons that are not a label and are allowed to stay.
///
/// Each is a question about a list of rows, or a filter, and none of them
/// decides what a single row says.
const Set<String> _allowed = <String>{
  // The worst state of a set, ranked; the loop variable is compared, not pass.
  'lib/screens/flat_slab_screen.dart',
};

void main() {
  test('no page turns a verdict into two words with a ternary', () {
    final List<String> bad = <String>[];
    for (final Directory dir in <Directory>[
      Directory('lib/screens'),
      Directory('lib/widgets'),
    ]) {
      for (final FileSystemEntity e in dir.listSync(recursive: true)) {
        if (e is! File || !e.path.endsWith('.dart')) continue;
        if (_allowed.contains(e.path)) continue;
        final List<String> lines = e.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (_invents.hasMatch(lines[i])) {
            bad.add('${e.path}:${i + 1}: ${lines[i].trim()}');
          }
        }
      }
    }
    expect(
      bad,
      isEmpty,
      reason:
          'a page that compares the verdict to pass or fail inside a ternary '
          'prints "over" for every other state, and there are five:\n'
          '${bad.join('\n')}',
    );
  });
}
